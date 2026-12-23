import SwiftUI

struct RemoteDesktopView: View {

    @Environment(RemoteDesktopManager.self) private var manager
    @AppStorage("rdmGroupByFolder") private var groupByFolder = false
    @AppStorage("rdmShowRDP") private var showRDP = true
    @AppStorage("rdmShowVNC") private var showVNC = true
    @AppStorage("rdmShowSSH") private var showSSH = true
    @AppStorage("rdmShowSFTP") private var showSFTP = true

    var body: some View {
        if manager.isLoading {
            SkeletonView(rows: 5)
        } else if !manager.isRDMInstalled {
            WidgetErrorView(
                message: "Remote Desktop Manager not found",
                systemImage: "desktopcomputer",
                onRetry: { manager.refresh() }
            )
        } else if filteredConnections.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "desktopcomputer")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.3))
                Text("No connections")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 3) {
                    // Active sessions first
                    if !manager.activeSessions.isEmpty {
                        activeSessionsHeader
                    }

                    // Connection list
                    if groupByFolder {
                        groupedList
                    } else {
                        ForEach(filteredConnections) { conn in
                            connectionRow(conn)
                        }
                    }
                }
                .padding(6)
            }
        }
    }

    // MARK: - Filtered Connections

    private var filteredConnections: [RemoteDesktopManager.RDConnection] {
        manager.connections.filter { conn in
            switch conn.connectionType {
            case 1: return showRDP
            case 4: return showVNC
            case 25: return showSSH
            case 96: return showSFTP
            default: return true
            }
        }
    }

    // MARK: - Active Sessions Header

    @ViewBuilder
    private var activeSessionsHeader: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(.green)
                .frame(width: 5, height: 5)
            Text("\(manager.activeSessions.count) active")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.green.opacity(0.8))
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }

    // MARK: - Grouped List

    @ViewBuilder
    private var groupedList: some View {
        let groups = Dictionary(grouping: filteredConnections, by: { $0.groupName.isEmpty ? "Ungrouped" : topGroup($0.groupName) })
        let sortedKeys = groups.keys.sorted()

        ForEach(sortedKeys, id: \.self) { group in
            VStack(alignment: .leading, spacing: 2) {
                Text(group)
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.3))
                    .padding(.horizontal, 8)
                    .padding(.top, 4)

                ForEach(groups[group] ?? []) { conn in
                    connectionRow(conn)
                }
            }
        }
    }

    private func topGroup(_ path: String) -> String {
        let components = path.split(separator: "\\")
        return String(components.first ?? Substring(path))
    }

    // MARK: - Connection Row

    @ViewBuilder
    private func connectionRow(_ conn: RemoteDesktopManager.RDConnection) -> some View {
        Button { manager.launch(conn) } label: {
            HStack(spacing: 8) {
                Image(systemName: RemoteDesktopManager.connectionTypeIcon(for: conn.connectionType))
                    .font(.system(size: 10))
                    .foregroundStyle(typeColor(conn.connectionType))
                    .frame(width: 16)

                VStack(alignment: .leading, spacing: 1) {
                    Text(conn.name)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)

                    if !conn.groupName.isEmpty {
                        Text(truncatedGroup(conn.groupName))
                            .font(.system(size: 7))
                            .foregroundStyle(.white.opacity(0.25))
                            .lineLimit(1)
                    }
                }

                Spacer()

                if conn.isActive {
                    Circle()
                        .fill(.green)
                        .frame(width: 6, height: 6)
                }

                Text(conn.typeName)
                    .font(.system(size: 7, weight: .medium))
                    .foregroundStyle(.white.opacity(0.25))
            }
            .widgetCard(isActive: conn.isActive)
        }
        .buttonStyle(WidgetButtonStyle())
        .accessibilityLabel("\(conn.name), \(conn.typeName), \(conn.isActive ? "connected" : "disconnected")")
    }

    // MARK: - Helpers

    private func typeColor(_ type: Int) -> Color {
        switch type {
        case 1: .blue
        case 4: .purple
        case 25: .green
        case 96: .orange
        default: .gray
        }
    }

    private func truncatedGroup(_ path: String) -> String {
        let components = path.split(separator: "\\")
        if components.count <= 2 { return path.replacingOccurrences(of: "\\", with: " › ") }
        return "… › " + components.suffix(2).joined(separator: " › ")
    }
}
