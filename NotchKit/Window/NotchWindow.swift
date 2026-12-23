import AppKit
import os

/// Transparent, borderless NSWindow that overlays the hardware notch.
/// Uses ignoresMouseEvents for click pass-through when closed.
/// File drops work when the nook is OPEN (ignoresMouseEvents = false).
final class NotchWindow: NSWindow {

    var allowsKeyStatus: Bool = false

    /// Rect (in window coordinates) where mouse events should be handled.
    /// Events outside this rect are dropped; see `sendEvent`.
    /// Set to .zero to disable filtering (e.g. in closed state).
    var activeContentRect: NSRect = .zero

    /// Called when the user interacts with the nook content (click, scroll, drag).
    /// Used to reset the auto-close timer.
    var onUserInteraction: (() -> Void)?

    convenience init(screen: NSScreen?) {
        self.init(
            contentRect: .zero,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        if let screen {
            setFrame(screen.frame, display: false)
        }
        configure()
    }

    private func configure() {
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false

        // ARC owns this window's lifetime: NotchWindowController holds a strong
        // reference and clears it in teardown(). Without this, a code-created
        // NSWindow defaults isReleasedWhenClosed to true, so close() issues an
        // extra unbalanced release — over-releasing the window and leaving a
        // zombie that crashes (EXC_BAD_ACCESS) on the next display-reconfig or
        // wake rebuild, when teardown() → close() fires.
        isReleasedWhenClosed = false

        // No AppKit order-in/out animations: those run as an NSAnimation on a
        // background thread, which deadlocks against AppKit's display-link
        // rebuild if a monitor is unplugged mid-animation (see
        // `NSWindow.fadeContent`). All visible motion is in SwiftUI anyway.
        animationBehavior = .none

        // Use .screenSaver level -- high enough to be above menu bar
        // but not so high that the window server excludes it from drag sessions.
        level = .screenSaver

        collectionBehavior = [
            .canJoinAllSpaces,
            .stationary,
            .fullScreenAuxiliary,
            .ignoresCycle
        ]

        // The local monitor in NotchGestureRecognizer only sees mouseMoved
        // over this window if it asks for them; hover is event-driven.
        acceptsMouseMovedEvents = true

        isMovable = false
        isMovableByWindowBackground = false
        ignoresMouseEvents = true

        titlebarAppearsTransparent = true
        titleVisibility = .hidden

        Logger.window.debug("NotchWindow configured")
    }

    override var canBecomeKey: Bool { allowsKeyStatus }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    // MARK: - Click pass-through for transparent regions

    /// Accept mouse events only while the cursor is over the visible nook, so
    /// clicks on the transparent rest of the window reach the menu bar or app
    /// underneath natively (mouse-down and mouse-up together). Called on every
    /// cursor sample from NotchGestureRecognizer.
    func updateMousePassThrough(cursor: NSPoint, state: NotchViewModel.State) {
        // Never flip mid-press: a drag that starts on the nook and leaves it
        // (a swipe) must deliver its mouse-up here, not to the app below.
        if !ignoresMouseEvents && NSEvent.pressedMouseButtons != 0 { return }
        let contentRect = activeContentRect == .zero ? .zero : convertToScreen(activeContentRect)
        let ignore = MousePassThrough.ignoresMouse(state: state, cursor: cursor, contentRect: contentRect)
        if ignoresMouseEvents != ignore {
            ignoresMouseEvents = ignore
        }
    }

    /// `updateMousePassThrough` normally keeps events outside the nook from
    /// arriving at all. One can still slip in when a click races the cursor
    /// sample on leaving the nook, and that one is dropped.
    ///
    /// Never re-post such an event with `CGEvent.post`. A posted click moves the
    /// cursor back to where it happened, and if the window receives its own copy
    /// it posts another, which pins the cursor until NotchKit quits.
    override func sendEvent(_ event: NSEvent) {
        if activeContentRect != .zero {
            switch event.type {
            case .leftMouseDown, .rightMouseDown, .scrollWheel:
                guard MousePassThrough.contains(event.locationInWindow, in: activeContentRect) else { return }
                onUserInteraction?()
            case .leftMouseDragged, .keyDown:
                onUserInteraction?()
            default:
                break
            }
        }
        super.sendEvent(event)
    }
}

/// Pure decision for `NotchWindow.updateMousePassThrough`.
enum MousePassThrough {

    /// Whether the nook window should ignore the mouse with the cursor at
    /// `cursor` (screen coordinates). `contentRect` is the visible nook in
    /// screen coordinates, or `.zero` when not yet known.
    static func ignoresMouse(state: NotchViewModel.State, cursor: NSPoint, contentRect: NSRect) -> Bool {
        switch state {
        case .closed:
            return true
        case .hovering, .open, .expanded:
            guard contentRect != .zero else { return false }
            return !contains(cursor, in: contentRect)
        }
    }

    /// Whether `point` is on the nook. Every check of a pointer position against
    /// the content rect must use this, so that they agree at the top edge:
    /// NSRect.contains excludes maxY, but a cursor pushed against the top of the
    /// screen reports exactly maxY -- right where the notch is.
    static func contains(_ point: NSPoint, in contentRect: NSRect) -> Bool {
        NSRect(x: contentRect.minX, y: contentRect.minY,
               width: contentRect.width, height: contentRect.height + 1).contains(point)
    }
}
