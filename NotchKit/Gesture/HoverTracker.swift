import AppKit
import os

/// Tracks whether the mouse cursor is hovering over the notch area.
/// Fed a cursor sample on every mouse move (and on hit-rect changes) -- only
/// triggers callbacks on state TRANSITIONS, not on every sample.
///
/// Enter/exit delays are read from UserDefaults on each sample so changes
/// in Settings take effect immediately.
final class HoverTracker {

    private(set) var isHovering = false

    /// Whether we've already started the exit timer (prevents re-debouncing on every sample).
    private var exitPending = false
    private var exitTimer: Timer?
    private var enterTimer: Timer?

    /// Current enter/exit delays. Read on every use so Settings changes take
    /// effect immediately; injectable so tests don't depend on UserDefaults.
    private let enterDelay: () -> TimeInterval
    private let exitDelay: () -> TimeInterval

    init(
        enterDelay: @escaping () -> TimeInterval = HoverTracker.defaultsEnterDelay,
        exitDelay: @escaping () -> TimeInterval = HoverTracker.defaultsExitDelay
    ) {
        self.enterDelay = enterDelay
        self.exitDelay = exitDelay
    }

    /// Enter delay from UserDefaults (default 50ms). 0 means instant.
    static func defaultsEnterDelay() -> TimeInterval {
        guard UserDefaults.standard.object(forKey: "hoverEnterDelay") != nil else { return 0.05 }
        return UserDefaults.standard.double(forKey: "hoverEnterDelay")
    }

    /// Exit delay from UserDefaults (default 300ms, floor 10ms).
    static func defaultsExitDelay() -> TimeInterval {
        guard UserDefaults.standard.object(forKey: "hoverExitDelay") != nil else { return 0.3 }
        return max(0.01, UserDefaults.standard.double(forKey: "hoverExitDelay"))
    }

    var onHoverEnter: (() -> Void)?
    var onHoverExit: (() -> Void)?

    func update(mouseLocation: NSPoint, hitRect: NSRect, isNookActive: Bool = false) {
        let inside = hitRect.contains(mouseLocation)

        if inside {
            // Mouse is inside -- cancel any pending exit
            if exitPending {
                exitTimer?.invalidate()
                exitTimer = nil
                exitPending = false
            }

            // If nook is already open/active, mark as hovering immediately
            if isNookActive {
                if enterTimer != nil {
                    enterTimer?.invalidate()
                    enterTimer = nil
                }
                isHovering = true
            } else if !isHovering && enterTimer == nil {
                // Trigger enter if not already hovering
                let delay = enterDelay()
                if delay <= 0 {
                    // Instant — no timer needed
                    isHovering = true
                    onHoverEnter?()
                } else {
                    enterTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                        guard let self, !self.isHovering else { return }
                        self.isHovering = true
                        self.enterTimer = nil
                        self.onHoverEnter?()
                    }
                }
            }
        } else {
            // Mouse is outside -- cancel any pending enter
            if enterTimer != nil {
                enterTimer?.invalidate()
                enterTimer = nil
            }

            // Start exit timer ONCE (don't restart on every sample).
            // Triggers whenever the cursor is outside and either hovering IS true
            // OR the nook is active (open/expanded).
            if (isHovering || isNookActive) && !exitPending {
                exitPending = true
                exitTimer = Timer.scheduledTimer(withTimeInterval: exitDelay(), repeats: false) { [weak self] _ in
                    guard let self else { return }
                    self.isHovering = false
                    self.exitPending = false
                    self.exitTimer = nil
                    self.onHoverExit?()
                }
            }
        }
    }

    func forceHoverState(_ hovering: Bool) {
        if !hovering {
            enterTimer?.invalidate()
            enterTimer = nil
            exitTimer?.invalidate()
            exitTimer = nil
            exitPending = false
        }
        isHovering = hovering
    }

    func reset() {
        enterTimer?.invalidate()
        exitTimer?.invalidate()
        enterTimer = nil
        exitTimer = nil
        exitPending = false
        isHovering = false
    }
}
