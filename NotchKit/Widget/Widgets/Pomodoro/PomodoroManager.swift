import Foundation
import Observation
import os

/// Manages Pomodoro timer state: work/break cycles with configurable durations.
@Observable
final class PomodoroManager {

    enum Phase: String {
        case idle
        case work
        case shortBreak
        case longBreak
    }

    // MARK: - State

    var phase: Phase = .idle
    var timeRemaining: TimeInterval = 0
    var completedPomodoros: Int = 0
    var isRunning: Bool { phase != .idle && timer != nil }

    // MARK: - Settings

    var workDuration: TimeInterval = 25 * 60        // 25 minutes
    var shortBreakDuration: TimeInterval = 5 * 60   // 5 minutes
    var longBreakDuration: TimeInterval = 15 * 60   // 15 minutes
    var pomodorosBeforeLongBreak: Int = 4

    // MARK: - Internal

    private var timer: Timer?

    // MARK: - Controls

    func startWork() {
        phase = .work
        timeRemaining = workDuration
        startTimer()
        Logger.widget.info("Pomodoro: work started (\(Int(self.workDuration / 60))m)")
    }

    func startBreak() {
        let isLong = completedPomodoros > 0 && completedPomodoros % pomodorosBeforeLongBreak == 0
        phase = isLong ? .longBreak : .shortBreak
        timeRemaining = isLong ? longBreakDuration : shortBreakDuration
        startTimer()
        Logger.widget.info("Pomodoro: \(self.phase.rawValue) started")
    }

    func pause() {
        timer?.invalidate()
        timer = nil
    }

    func resume() {
        guard phase != .idle, timer == nil else { return }
        startTimer()
    }

    func reset() {
        timer?.invalidate()
        timer = nil
        phase = .idle
        timeRemaining = 0
        completedPomodoros = 0
    }

    func skip() {
        timer?.invalidate()
        timer = nil
        handlePhaseComplete()
    }

    // MARK: - Timer

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func tick() {
        guard timeRemaining > 0 else {
            handlePhaseComplete()
            return
        }
        timeRemaining -= 1
    }

    private func handlePhaseComplete() {
        timer?.invalidate()
        timer = nil

        switch phase {
        case .work:
            completedPomodoros += 1
            Logger.widget.info("Pomodoro: work complete (#\(self.completedPomodoros))")
            startBreak()
        case .shortBreak, .longBreak:
            Logger.widget.info("Pomodoro: break complete, ready for work")
            phase = .idle
        case .idle:
            break
        }
    }

    // MARK: - Display

    var timeString: String {
        let minutes = Int(timeRemaining) / 60
        let seconds = Int(timeRemaining) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var phaseLabel: String {
        switch phase {
        case .idle: "Ready"
        case .work: "Focus"
        case .shortBreak: "Short Break"
        case .longBreak: "Long Break"
        }
    }

    var phaseColor: String {
        switch phase {
        case .idle: "gray"
        case .work: "red"
        case .shortBreak: "green"
        case .longBreak: "blue"
        }
    }

    var progress: Double {
        let total: TimeInterval
        switch phase {
        case .idle: return 0
        case .work: total = workDuration
        case .shortBreak: total = shortBreakDuration
        case .longBreak: total = longBreakDuration
        }
        guard total > 0 else { return 0 }
        return 1 - (timeRemaining / total)
    }
}
