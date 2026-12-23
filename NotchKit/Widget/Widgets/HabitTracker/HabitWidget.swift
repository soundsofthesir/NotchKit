import SwiftUI

struct HabitTrackerWidget: NookWidget {

    let manager: HabitManager

    var identifier: WidgetIdentifier { .habitTracker }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        HabitView().environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let done = manager.habits.filter(\.isCompletedToday).count
        let total = manager.habits.count
        if total > 0 {
            HStack(spacing: 3) {
                Image(systemName: "flame")
                    .font(.system(size: 7))
                    .foregroundStyle(done == total ? .green.opacity(0.7) : .orange.opacity(0.5))
                Text("\(done)/\(total)")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
