import SwiftUI

/// ProtonVPN widget — shows VPN connection status with server details.
struct ProtonVPNWidget: NookWidget {

    let manager: ProtonVPNManager

    var identifier: WidgetIdentifier { .protonVPN }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        ProtonVPNView()
            .environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        HStack(spacing: 3) {
            Image(systemName: manager.isConnected ? "shield.checkered" : "shield.slash")
                .font(.system(size: 7))
                .foregroundStyle(manager.isConnected ? .green.opacity(0.7) : .white.opacity(0.4))
            if manager.isConnected, !manager.countryCode.isEmpty {
                Text(manager.countryCode)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
