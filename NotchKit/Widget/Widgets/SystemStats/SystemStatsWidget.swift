import SwiftUI

struct SystemStatsWidget: NookWidget {

    let manager: SystemStatsManager

    var identifier: WidgetIdentifier { .systemStats }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        SystemStatsView()
            .environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "cpu")
                .font(.system(size: 7))
                .foregroundStyle(.white.opacity(0.4))
            Text("\(Int(manager.cpuUsage * 100))%")
                .font(.system(size: 9, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.6))
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
