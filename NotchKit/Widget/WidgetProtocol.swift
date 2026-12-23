import SwiftUI

// MARK: - Widget Sizing

/// Describes how many grid cells a widget wants in the nook layout.
struct WidgetSize: Equatable, Sendable {
    var minCells: Int
    var maxCells: Int
    var preferredCells: Int

    static let small  = WidgetSize(minCells: 1, maxCells: 2, preferredCells: 1)
    static let medium = WidgetSize(minCells: 2, maxCells: 4, preferredCells: 2)
    static let large  = WidgetSize(minCells: 3, maxCells: 6, preferredCells: 3)
}

// MARK: - Widget Context

/// Injected into each widget by the nook container. Provides information
/// about the widget's display environment.
@Observable
final class WidgetContext {
    let identifier: WidgetIdentifier
    var isExpanded: Bool = false
    var availableWidth: CGFloat = 0
    var availableHeight: CGFloat = 0

    init(identifier: WidgetIdentifier) {
        self.identifier = identifier
    }
}

// MARK: - Widget Protocol

/// Every built-in or future plugin widget conforms to this protocol.
/// The protocol uses associated types for type-safe views while providing
/// default implementations for optional capabilities.
protocol NookWidget: Identifiable where ID == WidgetIdentifier {
    associatedtype WidgetBody: View
    associatedtype SettingsBody: View
    associatedtype LiveActivityBody: View

    /// Unique, stable identifier for this widget type.
    var identifier: WidgetIdentifier { get }

    /// How many cells this widget wants in the grid.
    var size: WidgetSize { get }

    /// The main widget view rendered inside the nook grid.
    @ViewBuilder func body(context: WidgetContext) -> WidgetBody

    /// Optional settings view shown in the Settings window.
    @ViewBuilder func settingsView() -> SettingsBody

    /// Optional compact live-activity view for the closed/hovering notch state.
    @ViewBuilder func liveActivityView(context: WidgetContext) -> LiveActivityBody

    /// Called when the widget is enabled. Acquire resources, start observers.
    func onActivate()

    /// Called when the widget is disabled or app shuts down. Release resources.
    func onDeactivate()
}

// MARK: - Default Implementations

extension NookWidget {
    var id: WidgetIdentifier { identifier }

    func settingsView() -> some View { EmptyView() }
    func liveActivityView(context: WidgetContext) -> some View { EmptyView() }
    func onActivate() {}
    func onDeactivate() {}
}

// MARK: - Type-Erased Wrapper

/// Wraps any NookWidget for storage in homogeneous collections.
/// Necessary because Swift protocols with associated types can't be
/// stored directly in arrays.
struct AnyNookWidget: Identifiable {
    let identifier: WidgetIdentifier
    let size: WidgetSize
    private let _body: (WidgetContext) -> AnyView
    private let _settingsView: () -> AnyView
    private let _liveActivityView: (WidgetContext) -> AnyView
    private let _onActivate: () -> Void
    private let _onDeactivate: () -> Void

    var id: WidgetIdentifier { identifier }

    init<W: NookWidget>(_ widget: W) {
        self.identifier = widget.identifier
        self.size = widget.size
        self._body = { context in AnyView(widget.body(context: context)) }
        self._settingsView = { AnyView(widget.settingsView()) }
        self._liveActivityView = { context in AnyView(widget.liveActivityView(context: context)) }
        self._onActivate = widget.onActivate
        self._onDeactivate = widget.onDeactivate
    }

    func body(context: WidgetContext) -> AnyView { _body(context) }
    func settingsView() -> AnyView { _settingsView() }
    func liveActivityView(context: WidgetContext) -> AnyView { _liveActivityView(context) }
    func onActivate() { _onActivate() }
    func onDeactivate() { _onDeactivate() }
}
