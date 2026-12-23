import SwiftUI

struct NetworkDebugView: View {

    @Environment(NetworkDebugManager.self) private var manager

    var body: some View {
        VStack(spacing: 2) {
            infoRow("IF", value: manager.activeInterface.isEmpty ? "—" : manager.activeInterface)
            infoRow("LAN", value: manager.localIP.isEmpty ? "—" : manager.localIP)
            infoRow("WAN", value: manager.publicIP.isEmpty ? "—" : manager.publicIP)
            infoRow("GW", value: manager.gatewayIP.isEmpty ? "—" : manager.gatewayIP)

            if !manager.dnsServers.isEmpty {
                infoRow("DNS", value: manager.dnsServers.first ?? "—")
            }

            if let ms = manager.latencyMs {
                infoRow("Ping", value: String(format: "%.0fms", ms),
                        valueColor: ms < 50 ? .green : ms < 150 ? .yellow : .red)
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func infoRow(_ label: String, value: String, valueColor: Color = .white) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.system(size: 7, weight: .medium))
                .foregroundStyle(.white.opacity(0.25))
            Text(value)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(valueColor.opacity(0.7))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
