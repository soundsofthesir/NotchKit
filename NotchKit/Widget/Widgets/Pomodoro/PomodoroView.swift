import SwiftUI

/// Pomodoro timer display with circular progress, time, and controls.
struct PomodoroView: View {

    @Environment(PomodoroManager.self) private var manager

    var body: some View {
        VStack(spacing: 4) {
            // Phase label
            Text(manager.phaseLabel)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(phaseColor.opacity(0.8))

            // Circular timer
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.1), lineWidth: 3)

                Circle()
                    .trim(from: 0, to: manager.progress)
                    .stroke(phaseColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: manager.progress)

                VStack(spacing: 1) {
                    Text(manager.timeString)
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                    Text("#\(manager.completedPomodoros)")
                        .font(.system(size: 8))
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
            .frame(width: 62, height: 62)

            // Controls
            HStack(spacing: 8) {
                if manager.phase == .idle {
                    controlButton(icon: "play.fill", label: "Start") {
                        manager.startWork()
                    }
                } else {
                    if manager.isRunning {
                        controlButton(icon: "pause.fill", label: "Pause") {
                            manager.pause()
                        }
                    } else {
                        controlButton(icon: "play.fill", label: "Resume") {
                            manager.resume()
                        }
                    }

                    controlButton(icon: "forward.fill", label: "Skip") {
                        manager.skip()
                    }

                    controlButton(icon: "stop.fill", label: "Reset") {
                        manager.reset()
                    }
                }
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var phaseColor: Color {
        switch manager.phase {
        case .idle: .gray
        case .work: .red
        case .shortBreak: .green
        case .longBreak: .blue
        }
    }

    @ViewBuilder
    private func controlButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.7))
                .frame(width: 20, height: 20)
        }
        .buttonStyle(.plain)
        .help(label)
    }
}
