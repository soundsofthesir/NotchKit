import Foundation
import Observation
import os

/// A registered widget and its metadata, stored together in the registry.
struct RegisteredWidget {
    let widget: AnyNookWidget
    let metadata: WidgetMetadata
}

/// Central registry of all available widgets. Manages registration, enabled state,
/// and display ordering. Persists enabled widget list to UserDefaults.
@Observable
final class WidgetRegistry {

    /// All registered widgets keyed by identifier.
    private(set) var registered: [WidgetIdentifier: RegisteredWidget] = [:]

    /// Ordered list of enabled widget identifiers (persisted).
    /// Guaranteed unique — duplicates are stripped on set.
    var enabledOrder: [WidgetIdentifier] = [] {
        didSet {
            // Strip any duplicates that slipped in (preserves first occurrence)
            var seen = Set<WidgetIdentifier>()
            let deduped = enabledOrder.filter { seen.insert($0).inserted }
            if deduped.count != enabledOrder.count {
                enabledOrder = deduped
                return  // didSet will re-fire with clean array
            }
            changeCounter += 1
            persistEnabledOrder()
        }
    }

    /// Bumped on every change. SwiftUI views can observe this to force re-render.
    var changeCounter: Int = 0

    /// Set by toggle icon hover to highlight the corresponding widget in the grid.
    var highlightedWidget: WidgetIdentifier?

    /// All registered identifiers (built-in + plugins), sorted by display name.
    var allIdentifiers: [WidgetIdentifier] {
        registered.keys.sorted { lhs, rhs in
            let lhsName = registered[lhs]?.metadata.displayName ?? lhs.rawValue
            let rhsName = registered[rhs]?.metadata.displayName ?? rhs.rawValue
            return lhsName.localizedCaseInsensitiveCompare(rhsName) == .orderedAscending
        }
    }

    /// Enabled widgets in display order.
    var enabledWidgets: [AnyNookWidget] {
        // Touch changeCounter so SwiftUI tracks it
        _ = changeCounter
        return enabledOrder.compactMap { registered[$0]?.widget }
    }

    // MARK: - Metadata Access

    /// Look up metadata for a widget identifier. Returns nil if not registered.
    func metadata(for id: WidgetIdentifier) -> WidgetMetadata? {
        registered[id]?.metadata
    }

    // MARK: - Registration

    func register<W: NookWidget>(_ widget: W, metadata: WidgetMetadata) {
        let wrapped = AnyNookWidget(widget)
        registered[widget.identifier] = RegisteredWidget(widget: wrapped, metadata: metadata)
        Logger.widget.info("Registered widget: \(widget.identifier.rawValue)")
    }

    // MARK: - Enable / Disable

    func setEnabled(_ ids: [WidgetIdentifier]) {
        enabledOrder = ids.filter { registered[$0] != nil }
    }

    func enable(_ id: WidgetIdentifier) {
        guard registered[id] != nil, !enabledOrder.contains(id) else { return }
        // Enabling from Settings means "show this widget." Clear any stale
        // hidden flag so the widget actually appears in the nook — otherwise
        // visibleWidgets filters it out and it never renders (even after a
        // restart, since hiddenWidgets is persisted).
        hiddenWidgets.remove(id)
        enabledOrder.append(id)
        registered[id]?.widget.onActivate()
    }

    func disable(_ id: WidgetIdentifier) {
        registered[id]?.widget.onDeactivate()
        enabledOrder.removeAll { $0 == id }
        // Keep hiddenWidgets a strict subset of enabledOrder. Without this the
        // id lingers in hiddenWidgets, so re-enabling later leaves the widget
        // enabled-but-invisible.
        hiddenWidgets.remove(id)
    }

    func isEnabled(_ id: WidgetIdentifier) -> Bool {
        enabledOrder.contains(id)
    }

    // MARK: - Visibility (show/hide without disabling)

    /// Widgets hidden from the nook grid but still enabled and running.
    /// Persisted to UserDefaults so visibility state survives restarts.
    var hiddenWidgets: Set<WidgetIdentifier> = [] {
        didSet { persistHidden() }
    }

    func isHidden(_ id: WidgetIdentifier) -> Bool {
        hiddenWidgets.contains(id)
    }

    func toggleHidden(_ id: WidgetIdentifier) {
        if hiddenWidgets.contains(id) {
            hiddenWidgets.remove(id)
        } else {
            hiddenWidgets.insert(id)
        }
        changeCounter += 1
    }

    /// Loads persisted hidden state. Must run after `loadPersistedOrder()` so
    /// `enabledOrder` is populated. Enforces the invariant that only enabled
    /// widgets can be hidden — stale ids left by older builds (hidden widgets
    /// that were later disabled) are dropped so they can't shadow a future
    /// enable and leave the widget invisible.
    func loadPersistedHidden() {
        guard let saved = UserDefaults.standard.stringArray(forKey: "hiddenWidgets") else { return }
        let loaded = Set(saved.compactMap { WidgetIdentifier(rawValue: $0) })
        hiddenWidgets = loaded.intersection(Set(enabledOrder))
    }

    private func persistHidden() {
        UserDefaults.standard.set(hiddenWidgets.map(\.rawValue), forKey: "hiddenWidgets")
    }

    /// Enabled widgets that are currently visible (not hidden).
    var visibleWidgets: [AnyNookWidget] {
        _ = changeCounter
        return enabledOrder
            .filter { !hiddenWidgets.contains($0) }
            .compactMap { registered[$0]?.widget }
    }

    // MARK: - Widget Sizing

    /// Half-cell grid size for snap-to-grid mode.
    static let gridUnit: CGFloat = WindowConstants.minimumCellWidth / 2  // 48px

    /// Returns the effective pixel width for a widget.
    /// Priority: live resize override > persisted user value > built-in default.
    func effectiveWidth(for id: WidgetIdentifier) -> CGFloat {
        _ = resizeCounter  // track for live resize re-renders
        let key = "widgetWidth_\(id.rawValue)"
        if UserDefaults.standard.object(forKey: key) != nil {
            let val = UserDefaults.standard.double(forKey: key)
            if val > 0 { return CGFloat(val) }
        }
        let cells = registered[id]?.widget.size.preferredCells
            ?? registered[id]?.metadata.defaultCells
            ?? 2
        return WindowConstants.minimumCellWidth * CGFloat(cells)
    }

    /// Width the open nook needs: visible widget widths plus spacing and
    /// horizontal padding, floored at `minWidth`. NotchView (drawing) and
    /// NotchWindowController (hit testing) both call this so they can't drift.
    func idealNookWidth(minWidth: CGFloat, hidingMedia: Bool, spacing: CGFloat, padding: CGFloat) -> CGFloat {
        let widths = visibleWidgets
            .map(\.identifier)
            .filter { !(hidingMedia && $0 == .mediaPlayer) }
            .map { effectiveWidth(for: $0) }
        return Self.nookWidth(widgetWidths: widths, minWidth: minWidth, spacing: spacing, padding: padding)
    }

    /// The arithmetic behind `idealNookWidth`, free of registry state.
    static func nookWidth(widgetWidths: [CGFloat], minWidth: CGFloat, spacing: CGFloat, padding: CGFloat) -> CGFloat {
        guard !widgetWidths.isEmpty else { return minWidth }
        let gaps = CGFloat(widgetWidths.count - 1) * spacing
        return max(minWidth, widgetWidths.reduce(0, +) + gaps + padding * 2)
    }

    /// For backwards compat — returns width divided by cell width, rounded.
    func effectiveCells(for id: WidgetIdentifier) -> Int {
        max(1, Int((effectiveWidth(for: id) / WindowConstants.minimumCellWidth).rounded()))
    }

    /// Incremented during live resize to trigger NookView re-render without
    /// firing the spring animation on NotchView (which tracks changeCounter).
    var resizeCounter: Int = 0

    func setWidth(_ width: CGFloat, for id: WidgetIdentifier, silent: Bool = false) {
        UserDefaults.standard.set(Double(width), forKey: "widgetWidth_\(id.rawValue)")
        if silent {
            resizeCounter += 1
        } else {
            changeCounter += 1
        }
    }

    func resetSize(for id: WidgetIdentifier) {
        UserDefaults.standard.removeObject(forKey: "widgetWidth_\(id.rawValue)")
        changeCounter += 1
    }

    // MARK: - Reorder

    func move(from source: IndexSet, to destination: Int) {
        enabledOrder.move(fromOffsets: source, toOffset: destination)
    }

    // MARK: - Lifecycle

    func activateAll() {
        for entry in enabledWidgets {
            entry.onActivate()
        }
    }

    func deactivateAll() {
        for entry in enabledWidgets {
            entry.onDeactivate()
        }
    }

    // MARK: - Persistence

    func loadPersistedOrder() {
        let saved = UserSettings.enabledWidgets
        if saved.isEmpty {
            // Default: enable a sensible subset that fits without scrolling
            enabledOrder = Self.defaultEnabledWidgets.filter { registered[$0] != nil }
        } else {
            // Deduplicate — preserves first occurrence of each widget
            var seen = Set<WidgetIdentifier>()
            enabledOrder = saved.compactMap { WidgetIdentifier(rawValue: $0) }
                .filter { registered[$0] != nil }
                .filter { seen.insert($0).inserted }
            seedNewDefaults()
        }
        Logger.widget.info("Loaded \(self.enabledOrder.count) enabled widgets")
    }

    /// Appends default widgets that did not exist when this install last saved its
    /// widget list, so a new built-in actually reaches people who already have
    /// settings on disk instead of only appearing for fresh installs.
    ///
    /// Seeding is recorded per identifier and happens exactly once, so a widget the
    /// user later removes stays removed rather than reappearing on every launch.
    private func seedNewDefaults() {
        let key = "seededDefaultWidgets"

        // Installs that predate this bookkeeping get the pre-existing default set as
        // their baseline. Using the user's *current* list instead would treat any
        // default they had deliberately removed as brand new and resurrect it.
        let seeded = Set(UserDefaults.standard.stringArray(forKey: key) ?? Array(Self.legacyDefaults))

        let pending = Self.defaultEnabledWidgets.filter {
            registered[$0] != nil && !seeded.contains($0.rawValue) && !enabledOrder.contains($0)
        }

        if !pending.isEmpty {
            enabledOrder.append(contentsOf: pending)
            Logger.widget.info("Seeded new default widgets: \(pending.map(\.rawValue).joined(separator: ","))")
        }

        UserDefaults.standard.set(
            Array(seeded.union(Self.defaultEnabledWidgets.map(\.rawValue))),
            forKey: key
        )
    }

    /// The default set as it stood before per-widget seeding was introduced.
    /// Frozen on purpose — it is a migration baseline, not a live list, so it must
    /// not gain entries when `defaultEnabledWidgets` does.
    private static let legacyDefaults: Set<String> = [
        "mediaPlayer", "calendar", "clipboardHistory", "weather", "pomodoro",
    ]

    /// Default widgets enabled on first launch. Chosen to fit comfortably
    /// in the nook (total ~9 cells in 820px, scrollable if wider).
    static let defaultEnabledWidgets: [WidgetIdentifier] = [
        .mediaPlayer,      // 3 cells
        .calendar,         // 2 cells
        .clipboardHistory, // 2 cells
        .weather,          // 1 cell
        .pomodoro,         // 1 cell
        .usbCCable,        // 2 cells
        .claudeUsage       // 1 cell
    ]

    private func persistEnabledOrder() {
        UserSettings.enabledWidgets = enabledOrder.map(\.rawValue)
    }
}
