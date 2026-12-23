import AppKit
import os

/// An NSPanel subclass used when a widget needs keyboard input (e.g., Notes, Clipboard search).
/// NSPanel with .nonactivatingPanel style allows key status without stealing
/// app activation from the user's frontmost app.
final class NotchPanel: NSPanel {

    convenience init(contentRect: NSRect) {
        self.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Same display-reconfig deadlock guard as NotchWindow.
        animationBehavior = .none
        level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) + 1)
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]

        Logger.window.debug("NotchPanel created")
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}
