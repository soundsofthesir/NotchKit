import SwiftUI

struct CountdownWidget: NookWidget {

    let manager: CountdownManager

    var identifier: WidgetIdentifier { .countdown }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        CountdownView().environment(manager)
    }

    func settingsView() -> some View {
        CountdownSettings(manager: manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        if let next = manager.events.filter({ !$0.isPast }).sorted(by: { $0.targetDate < $1.targetDate }).first {
            HStack(spacing: 3) {
                Image(systemName: "hourglass")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.4))
                Text(next.remaining)
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
