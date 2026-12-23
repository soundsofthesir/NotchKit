import Observation

/// Whether the open nook is on screen.
///
/// The nook's content stays mounted while closed (rebuilding every widget on
/// each open made opening stutter), so views that animate continuously must
/// pause themselves while hidden. They read this instead of the environment
/// because widgets sit inside their own NSHostingView (`HorizontalScrollGuard`),
/// which environment values don't cross; observation tracking does.
@MainActor
@Observable
final class NookVisibility {

    static let shared = NookVisibility()

    private(set) var isVisible = false

    private init() {}

    func update(for state: NotchViewModel.State) {
        let visible = state == .open || state == .expanded
        if visible != isVisible { isVisible = visible }
    }
}
