import SwiftUI

/// Pomodoro focus timer widget with work/break cycles.
struct PomodoroWidget: NookWidget {

    let manager: PomodoroManager

    var identifier: WidgetIdentifier { .pomodoro }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        PomodoroView()
            .environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        // Compact timer on closed notch
        if manager.phase != .idle {
            HStack(spacing: 4) {
                Circle()
                    .fill(manager.phase == .work ? Color.red : Color.green)
                    .frame(width: 4, height: 4)
                Text(manager.timeString)
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
    }
}
