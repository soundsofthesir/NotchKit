import SwiftUI

struct SSHView: View {

    @Environment(SSHManager.self) private var manager

    var body: some View {
        if manager.hosts.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.3))
                Text("No SSH hosts")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
                Text("Add hosts to ~/.ssh/config")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.25))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(manager.hosts) { host in
                        SSHHostCard(host: host, manager: manager)
                    }
                }
                .padding(6)
            }
        }
    }
}

struct SSHHostCard: View {

    let host: SSHManager.SSHHost
    let manager: SSHManager

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(host.isConnected ? .green : .secondary.opacity(0.4))
                .frame(width: 6, height: 6)

            VStack(alignment: .leading, spacing: 1) {
                Text(host.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)

                HStack(spacing: 4) {
                    if let user = host.user {
                        Text("\(user)@")
                            .font(.system(size: 8, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.3))
                    }
                    Text(host.hostname)
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.35))
                    if let port = host.port, port != "22" {
                        Text(":\(port)")
                            .font(.system(size: 8, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.25))
                    }
                }
                .lineLimit(1)
            }

            Spacer()

            Button { manager.connect(host) } label: {
                Image(systemName: "arrow.right.circle")
                    .font(.system(size: 12))
                    .foregroundStyle(host.isConnected ? .green.opacity(0.6) : .white.opacity(0.4))
            }
            .buttonStyle(.plain)
        }
        .widgetCard(isActive: host.isConnected)
    }
}
