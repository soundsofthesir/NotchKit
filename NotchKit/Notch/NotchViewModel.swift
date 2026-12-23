import Foundation
import Observation
import os

/// State machine governing the notch overlay's visual state.
///
/// Anti-bounce strategy:
/// - The WindowController uses precomputed, fixed hit rects (not derived from current frame)
/// - The HoverTracker uses asymmetric debouncing (fast enter, slow exit)
/// - This ViewModel only guards against redundant same-state transitions
///
/// Auto-close: when enabled in settings, the nook automatically closes after
/// a configurable period of inactivity. Any state transition resets the timer.
@MainActor
@Observable
final class NotchViewModel {

    enum State: String, Equatable {
        case closed
        case hovering
        case open
        case expanded
    }

    // MARK: - State

    var state: State = .closed
    var isLocked: Bool = false

    // MARK: - Timers

    private var autoCloseTimer: Timer?
    private var autoUnlockTimer: Timer?

    // MARK: - Computed

    var shouldShowNook: Bool { state == .open || state == .expanded }
    var shouldAcceptClicks: Bool { state != .closed }

    // MARK: - Transitions

    func hover() {
        guard state == .closed else { return }
        setState(.hovering)
    }

    func unhover() {
        guard !isLocked else { return }
        guard state == .hovering || state == .open || state == .expanded else { return }
        setState(.closed)
    }

    func open() {
        guard state != .open, state != .expanded else { return }
        setState(.open)
    }

    func close() {
        guard !isLocked, state != .closed else { return }
        setState(.closed)
    }

    func expand() {
        setState(.expanded)
    }

    func collapse() {
        setState(.open)
    }

    func toggleLock() {
        isLocked.toggle()
        if isLocked {
            cancelAutoClose()
            scheduleAutoUnlock()
        } else {
            autoUnlockTimer?.invalidate()
            autoUnlockTimer = nil
            scheduleAutoCloseIfNeeded()
        }
    }

    /// Auto-unlock after 1 hour to prevent forgotten locks.
    private func scheduleAutoUnlock() {
        autoUnlockTimer?.invalidate()
        autoUnlockTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: false) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.isLocked else { return }
                Logger.notch.debug("Auto-unlock after 1 hour")
                self.isLocked = false
                self.scheduleAutoCloseIfNeeded()
            }
        }
    }

    /// Call when the user interacts with the nook (mouse move, click, key press)
    /// to reset the auto-close countdown.
    func resetAutoClose() {
        guard shouldShowNook else { return }
        scheduleAutoCloseIfNeeded()
    }

    // MARK: - Internal

    private func setState(_ newState: State) {
        guard newState != state else { return }
        Logger.notch.debug("\(self.state.rawValue) -> \(newState.rawValue)")
        NotchSignposts.beginTransition(from: state, to: newState)
        state = newState
        NookVisibility.shared.update(for: newState)

        if newState == .open || newState == .expanded {
            scheduleAutoCloseIfNeeded()
        } else {
            cancelAutoClose()
        }
    }

    private func scheduleAutoCloseIfNeeded() {
        cancelAutoClose()
        guard !isLocked else { return }
        guard UserDefaults.standard.bool(forKey: "autoCloseEnabled") else { return }
        let delay = UserDefaults.standard.double(forKey: "autoCloseDelay")
        let timeout = delay > 0 ? delay : 10.0

        autoCloseTimer = Timer.scheduledTimer(withTimeInterval: timeout, repeats: false) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, !self.isLocked else { return }
                Logger.notch.debug("Auto-close triggered after \(timeout)s")
                self.setState(.closed)
            }
        }
    }

    private func cancelAutoClose() {
        autoCloseTimer?.invalidate()
        autoCloseTimer = nil
    }
}
