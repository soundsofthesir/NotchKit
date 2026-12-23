import Foundation
import Observation
import os

/// Manages Quick Peek -- temporary popup that shows briefly when
/// a song changes, an event is upcoming, or the timer phase changes.
@Observable
final class QuickPeekManager {

    enum PeekContent: Equatable {
        case songChange(title: String, artist: String)
        case upcomingEvent(title: String, minutesUntil: Int)
        case pomodoroPhase(phase: String, timeRemaining: String)
    }

    var currentPeek: PeekContent?
    var isShowing: Bool = false

    private var dismissTimer: Timer?
    private let displayDuration: TimeInterval = 3.0

    // MARK: - Show

    func show(_ content: PeekContent) {
        currentPeek = content
        isShowing = true

        dismissTimer?.invalidate()
        dismissTimer = Timer.scheduledTimer(withTimeInterval: displayDuration, repeats: false) { [weak self] _ in
            self?.dismiss()
        }

        Logger.notch.debug("Quick Peek: showing \(String(describing: content))")
    }

    func dismiss() {
        isShowing = false
        dismissTimer?.invalidate()
        dismissTimer = nil

        // Clear content after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            if self?.isShowing == false {
                self?.currentPeek = nil
            }
        }
    }

    // MARK: - Triggers

    func onSongChange(title: String, artist: String) {
        show(.songChange(title: title, artist: artist))
    }

    func onUpcomingEvent(title: String, minutesUntil: Int) {
        show(.upcomingEvent(title: title, minutesUntil: minutesUntil))
    }

    func onPomodoroPhaseChange(phase: String, timeRemaining: String) {
        show(.pomodoroPhase(phase: phase, timeRemaining: timeRemaining))
    }
}
