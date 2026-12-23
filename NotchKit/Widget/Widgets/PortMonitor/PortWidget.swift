import SwiftUI

struct PortMonitorWidget: NookWidget {

    let manager: PortManager

    var identifier: WidgetIdentifier { .portMonitor }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        PortView()
            .environment(manager)
    }

    func settingsView() -> some View {
        PortSettings()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let count = manager.ports.count
        if count > 0 {
            HStack(spacing: 3) {
                Image(systemName: "network")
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
