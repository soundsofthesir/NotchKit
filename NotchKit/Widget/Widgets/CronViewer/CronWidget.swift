import SwiftUI

struct CronViewerWidget: NookWidget {

    let manager: CronManager

    var identifier: WidgetIdentifier { .cronViewer }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        CronView().environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let count = manager.jobs.count
        if count > 0 {
            HStack(spacing: 3) {
                Image(systemName: "clock.arrow.2.circlepath")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.4))
                Text("\(count)")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
