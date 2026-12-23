import SwiftUI

/// Network Monitor widget — shows live bandwidth per interface.
struct NetMonitorWidget: NookWidget {

    let manager: NetMonitorManager

    var identifier: WidgetIdentifier { .networkMonitor }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        NetMonitorView()
            .environment(manager)
    }

    func settingsView() -> some View {
        NetMonitorSettings()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        HStack(spacing: 4) {
            HStack(spacing: 1) {
                Image(systemName: "arrow.down")
                    .font(.system(size: 6))
                    .foregroundStyle(.green.opacity(0.6))
                Text(NetMonitorManager.formatSpeed(manager.totalDownSpeed))
                    .font(.system(size: 8, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.5))
            }
            HStack(spacing: 1) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 6))
                    .foregroundStyle(.blue.opacity(0.6))
                Text(NetMonitorManager.formatSpeed(manager.totalUpSpeed))
                    .font(.system(size: 8, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
