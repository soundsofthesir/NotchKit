import SwiftUI

struct ProtonVPNView: View {

    @Environment(ProtonVPNManager.self) private var manager

    var body: some View {
        if manager.isLoading {
            SkeletonView(rows: 3)
        } else if !manager.isInstalled {
            WidgetErrorView(
                message: "ProtonVPN not installed",
                systemImage: "shield.slash"
            )
        } else {
            VStack(spacing: 8) {
                // Status icon
                Image(systemName: manager.isConnected ? "shield.checkered" : "shield.slash")
                    .font(.system(size: 28))
                    .foregroundStyle(manager.isConnected ? .green : .white.opacity(0.3))
                    .symbolRenderingMode(.hierarchical)

                if manager.isConnected {
                    connectedView
                } else {
                    disconnectedView
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var connectedView: some View {
        VStack(spacing: 4) {
            // Country flag + name
            HStack(spacing: 4) {
                Text(ProtonVPNManager.flag(for: manager.countryCode))
                    .font(.system(size: 14))
                Text(manager.serverCountry)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }

            // City
            if !manager.serverCity.isEmpty {
                Text(manager.serverCity)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.5))
            }

            // Server domain
            if !manager.serverDomain.isEmpty {
                Text(manager.serverDomain)
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.25))
                    .lineLimit(1)
            }

            Text("Connected")
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(.green.opacity(0.7))
                .padding(.top, 2)
        }
    }

    @ViewBuilder
    private var disconnectedView: some View {
        VStack(spacing: 6) {
            Text("Disconnected")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))

            Button { manager.openApp() } label: {
                Text("Open ProtonVPN")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(.white.opacity(0.08))
                    )
            }
            .buttonStyle(WidgetButtonStyle())
        }
    }
}
