import SwiftUI

/// Remote Desktop widget — shows connections from Devolutions Remote Desktop Manager
/// with quick-connect and active session tracking.
struct RemoteDesktopWidget: NookWidget {

    let manager: RemoteDesktopManager

    var identifier: WidgetIdentifier { .remoteDesktop }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        RemoteDesktopView()
            .environment(manager)
    }

    func settingsView() -> some View {
        RemoteDesktopSettings()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let active = manager.activeSessions.count
        if active > 0 {
            HStack(spacing: 3) {
                Image(systemName: "desktopcomputer")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.4))
                Text("\(active)")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.green.opacity(0.7))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
