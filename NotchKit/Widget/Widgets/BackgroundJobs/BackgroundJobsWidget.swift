import SwiftUI

struct BackgroundJobsWidget: NookWidget {

    let manager: BackgroundJobsManager

    var identifier: WidgetIdentifier { .backgroundJobs }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        BackgroundJobsView().environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let count = manager.jobs.count
        if count > 0 {
            HStack(spacing: 3) {
                Image(systemName: "gearshape.arrow.triangle.2.circlepath")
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
