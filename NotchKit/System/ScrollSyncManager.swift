import Foundation
import Observation

/// Shared scroll position for the nook widget grid.
/// When mirroring to multiple displays, all NookView instances
/// observe this and stay in sync.
@Observable
final class ScrollSyncManager {

    /// The widget currently scrolled to (leading edge).
    var scrollTarget: WidgetIdentifier?

    // MARK: - Persistence

    private let key = "savedScrollPosition"

    func save() {
        guard let target = scrollTarget else { return }
        UserDefaults.standard.set(target.rawValue, forKey: key)
    }

    func restore(from widgets: [AnyNookWidget]) -> WidgetIdentifier? {
        guard let raw = UserDefaults.standard.string(forKey: key) else { return nil }
        let id = WidgetIdentifier(rawValue: raw)
        return widgets.contains(where: { $0.identifier == id }) ? id : nil
    }

    func clear() {
        UserDefaults.standard.removeObject(forKey: key)
        scrollTarget = nil
    }
}
