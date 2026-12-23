import SwiftUI

struct DockerWidget: NookWidget {

    let manager: DockerManager

    var identifier: WidgetIdentifier { .docker }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        DockerView()
            .environment(manager)
    }

    func settingsView() -> some View {
        DockerSettings()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let running = manager.containers.filter(\.isRunning).count
        if running > 0 {
            HStack(spacing: 3) {
                Image(systemName: "shippingbox")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.4))
                Text("\(running)")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.green.opacity(0.7))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
