import AppKit
import os

/// Manages window level and interactive region based on state.
/// All visual animation is in SwiftUI. The window frame is set by
/// `NotchWindowController` from its `NookPlacement`.
///
/// `@MainActor`-isolated: every method mutates `NSWindow` state (`level`,
/// `ignoresMouseEvents`, `makeKeyAndOrderFront`), which AppKit requires on the
/// main thread. Isolation makes that contract compiler-enforced instead of
/// relying on all callers happening to be on the main thread.
@MainActor
final class NotchAnimator {

    private weak var window: NotchWindow?

    private let activeLevel = NSWindow.Level.screenSaver
    private let idleLevel = NSWindow.Level.statusBar

    init(window: NotchWindow) {
        self.window = window
    }

    /// Set window level and mouse interaction based on state.
    /// The window always accepts mouse events so we can detect clicks on the notch
    /// without relying on global event monitors (which require Accessibility permission).
    /// `NotchWindow.updateMousePassThrough` lets events outside the visible nook through.
    func applyState(_ state: NotchViewModel.State) {
        guard let window else { return }

        switch state {
        case .open, .expanded:
            window.level = activeLevel
            window.ignoresMouseEvents = false
            window.allowsKeyStatus = true
            window.makeKeyAndOrderFront(nil)
        case .hovering:
            // Accept events so taps and swipes work on the notch area.
            window.level = activeLevel
            window.ignoresMouseEvents = false
            window.allowsKeyStatus = false
        case .closed:
            // Fully transparent to clicks — hover polling detects the cursor
            // and transitions to .hovering where events are accepted.
            window.level = idleLevel
            window.ignoresMouseEvents = true
            window.allowsKeyStatus = false
        }
    }
}
