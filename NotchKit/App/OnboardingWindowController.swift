import AppKit
import SwiftUI

/// Manages the first-launch onboarding panel.
/// Shows once, then sets a UserDefaults flag so it never reappears.
final class OnboardingWindowController {

    private var window: NSPanel?
    private static let shownKey = "onboardingCompleted"

    var shouldShow: Bool {
        !UserDefaults.standard.bool(forKey: Self.shownKey)
    }

    func showIfNeeded() {
        guard shouldShow else { return }

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 300),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.center()

        let onDismiss = { [weak self] in
            UserDefaults.standard.set(true, forKey: Self.shownKey)
            self?.dismiss()
        }

        let view = OnboardingView(onDismiss: onDismiss)
        let hosting = NSHostingView(rootView: view)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = .clear
        panel.contentView = hosting

        panel.makeKeyAndOrderFront(nil)
        self.window = panel

        // Also dismiss the hint since onboarding covers it
        UserDefaults.standard.set(true, forKey: "cmdDragHintDismissed")
    }

    private func dismiss() {
        guard let window else { return }
        window.fadeContent(to: 0, duration: 0.25, timing: .default, completion: { [weak self] in
            self?.window?.close()
            self?.window = nil
        })
    }
}
