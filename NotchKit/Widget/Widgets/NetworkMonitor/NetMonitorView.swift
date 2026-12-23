import SwiftUI

struct NetMonitorView: View {

    @Environment(NetMonitorManager.self) private var manager

    var body: some View {
        if manager.isLoading {
            SkeletonView(rows: 3)
        } else {
            VStack(spacing: 6) {
                // Total bandwidth header
                HStack(spacing: 12) {
                    speedBadge(label: "↓", value: manager.totalDownSpeed, color: .green)
                    speedBadge(label: "↑", value: manager.totalUpSpeed, color: .blue)
                }
                .padding(.top, 4)

                // Sparkline
                if manager.downloadHistory.count > 2 {
                    SparklineView(data: manager.downloadHistory, color: .green)
                        .frame(height: 24)
                        .padding(.horizontal, 4)
                }

                // Per-interface list
                if !manager.interfaces.isEmpty {
                    Divider().opacity(0.15)

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 2) {
                            ForEach(manager.interfaces) { iface in
                                interfaceRow(iface)
                            }
                        }
                    }
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func speedBadge(label: String, value: Double, color: Color) -> some View {
        HStack(spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(color.opacity(0.7))
            Text(NetMonitorManager.formatSpeed(value))
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    @ViewBuilder
    private func interfaceRow(_ iface: NetMonitorManager.NetInterface) -> some View {
        HStack(spacing: 6) {
            Image(systemName: interfaceIcon(iface.name))
                .font(.system(size: 8))
                .foregroundStyle(.white.opacity(0.3))
                .frame(width: 12)

            Text(iface.displayName)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))

            Spacer()

            HStack(spacing: 8) {
                Text("↓ \(NetMonitorManager.formatSpeed(iface.speedIn))")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(.green.opacity(0.5))
                Text("↑ \(NetMonitorManager.formatSpeed(iface.speedOut))")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(.blue.opacity(0.5))
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(iface.displayName), download \(NetMonitorManager.formatSpeed(iface.speedIn)), upload \(NetMonitorManager.formatSpeed(iface.speedOut))")
    }

    private func interfaceIcon(_ name: String) -> String {
        if name.hasPrefix("en0") { return "wifi" }
        if name.hasPrefix("en") { return "cable.connector" }
        if name.hasPrefix("utun") { return "lock.shield" }
        if name.hasPrefix("bridge") { return "point.3.connected.trianglepath.dotted" }
        return "network"
    }
}
