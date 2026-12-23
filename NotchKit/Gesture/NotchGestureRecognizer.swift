import AppKit
import os

/// Detects hover, tap, and swipe gestures on the notch area.
///
/// Event-driven: global and local mouse-moved/dragged monitors feed `sample`,
/// so nothing runs while the cursor is still. (An earlier comment here claimed
/// global monitors miss mouseMoved in the menu bar; measured on macOS 26 they
/// do deliver there, including over the notch.) Two gaps events can't cover:
/// - the hit rect or open state changing under a still cursor (nook opened by
///   hotkey, display moved) -- handled by sampling on those changes;
/// - a missed exit while hovered/open -- handled by a slow safety poll that
///   runs only in those states.
final class NotchGestureRecognizer {

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var safetyTimer: Timer?
    private let hoverTracker: HoverTracker
    private let mouseLocation: () -> NSPoint
    private var gestureState = GestureState()
    private(set) var isRunning = false

    /// Re-check interval while hovered/open, in case a mouse event was missed.
    private static let safetyPollInterval: TimeInterval = 0.5

    /// The current hit-test rectangle for the notch area (in screen coordinates).
    var hitRect: NSRect = .zero {
        didSet { if hitRect != oldValue { sample() } }
    }

    /// Whether the nook is currently open or expanded.
    var isNookActive: Bool = false {
        didSet { if isNookActive != oldValue { sample() } }
    }

    var isSafetyPollRunning: Bool { safetyTimer != nil }

    init(
        hoverTracker: HoverTracker = HoverTracker(),
        mouseLocation: @escaping () -> NSPoint = { NSEvent.mouseLocation }
    ) {
        self.hoverTracker = hoverTracker
        self.mouseLocation = mouseLocation
    }

    // MARK: - Callbacks

    var onHoverEnter: (() -> Void)? {
        get { hoverTracker.onHoverEnter }
        set { hoverTracker.onHoverEnter = newValue }
    }

    var onHoverExit: (() -> Void)? {
        get { hoverTracker.onHoverExit }
        set { hoverTracker.onHoverExit = newValue }
    }

    var onTap: (() -> Void)?
    var onSwipe: ((GestureState.Direction) -> Void)?
    /// Every cursor sample. Drives the window's mouse pass-through.
    var onPointerSample: ((NSPoint) -> Void)?

    func setHoveringState(_ hovering: Bool) {
        hoverTracker.forceHoverState(hovering)
        updateSafetyPoll()
    }

    // MARK: - Lifecycle

    func start() {
        guard !isRunning else { return }
        isRunning = true

        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseUp, .leftMouseDragged]

        // Other apps' windows, the menu bar and the desktop.
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: moves.union(clicks)) { [weak self] event in
            self?.handle(event)
        }
        // Our own windows (the nook while it accepts the mouse).
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: moves.union(clicks)) { [weak self] event in
            self?.handle(event)
            return event
        }

        sample()
        Logger.gesture.info("Gesture recognizer started (event-driven hover)")
    }

    func stop() {
        isRunning = false
        safetyTimer?.invalidate()
        safetyTimer = nil
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        globalMonitor = nil
        localMonitor = nil
        hoverTracker.reset()
        Logger.gesture.info("Gesture recognizer stopped")
    }

    // MARK: - Hover Sampling

    /// Feed one cursor position to hover tracking and pass-through.
    func sample(at location: NSPoint? = nil) {
        guard isRunning else { return }
        let location = location ?? mouseLocation()
        hoverTracker.update(mouseLocation: location, hitRect: hitRect, isNookActive: isNookActive)
        onPointerSample?(location)
        updateSafetyPoll()
    }

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
            sample()
        default:
            break
        }
        handleClickEvent(event)
    }

    private func updateSafetyPoll() {
        let needed = isRunning && (isNookActive || hoverTracker.isHovering)
        if needed, safetyTimer == nil {
            safetyTimer = Timer.scheduledTimer(withTimeInterval: Self.safetyPollInterval, repeats: true) { [weak self] _ in
                self?.sample()
            }
        } else if !needed, let timer = safetyTimer {
            timer.invalidate()
            safetyTimer = nil
        }
    }

    // MARK: - Click/Drag Handling

    private func handleClickEvent(_ event: NSEvent) {
        let location = mouseLocation()

        switch event.type {
        case .leftMouseDown:
            if hitRect.contains(location) {
                gestureState.startLocation = location
                gestureState.currentLocation = location
            }

        case .leftMouseDragged:
            if gestureState.startLocation != .zero {
                gestureState.update(location: location)
            }

        case .leftMouseUp:
            if gestureState.startLocation != .zero {
                if gestureState.isSignificant {
                    Logger.gesture.debug("Swipe: \(String(describing: self.gestureState.direction))")
                    onSwipe?(gestureState.direction)
                } else if hitRect.contains(location) {
                    Logger.gesture.debug("Tap detected")
                    onTap?()
                }
                gestureState.reset()
            }

        default:
            break
        }
    }
}
