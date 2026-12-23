import SwiftUI

struct SSHConnectWidget: NookWidget {

    let manager: SSHManager

    var identifier: WidgetIdentifier { .sshConnect }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        SSHView()
            .environment(manager)
    }

    func settingsView() -> some View {
        SSHSettings()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let connected = manager.hosts.filter(\.isConnected).count
        if connected > 0 {
            HStack(spacing: 3) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.4))
                Text("\(connected)")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.green.opacity(0.7))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
