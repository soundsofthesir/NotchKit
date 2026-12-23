import SwiftUI

struct TmuxView: View {

    @Environment(TmuxManager.self) private var manager

    @State private var showNewSessionField = false
    @State private var newSessionName = ""
    @State private var sessionToKill: TmuxManager.TmuxSession?

    var body: some View {
        VStack(spacing: 0) {
            if !manager.isTmuxInstalled {
                notInstalledView
            } else {
                sessionContent
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert(
            "Kill Session",
            isPresented: Binding(
                get: { sessionToKill != nil },
                set: { if !$0 { sessionToKill = nil } }
            ),
            presenting: sessionToKill
        ) { session in
            Button("Cancel", role: .cancel) {}
            Button("Kill", role: .destructive) {
                manager.killSession(session)
            }
        } message: { session in
            Text("Are you sure you want to kill \"\(session.name)\"? This will terminate all running processes in the session.")
        }
        .alert(
            "Permission Required",
            isPresented: Bindable(manager).showPermissionAlert
        ) {
            Button("Open Settings") {
                manager.openAppManagementSettings()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("NotchKit needs App Management permission to open terminal sessions. Enable it in Privacy & Security → App Management.")
        }
    }

    // MARK: - Session Content

    private var sessionContent: some View {
        VStack(spacing: 6) {
            if manager.canRestore {
                restoreBanner
            }

            if manager.sessions.isEmpty && !showNewSessionField && !manager.canRestore {
                emptyView
            } else if !manager.sessions.isEmpty {
                sessionList
            }

            Spacer(minLength: 0)

            // Bottom bar: new session
            bottomBar
        }
    }

    // MARK: - Session List

    private var sessionList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 4) {
                ForEach(manager.sessions) { session in
                    sessionRow(session)
                }
            }
        }
    }

    @ViewBuilder
    private func sessionRow(_ session: TmuxManager.TmuxSession) -> some View {
        HStack(spacing: 8) {
            // Attached indicator
            Circle()
                .fill(session.isAttached ? .green : .white.opacity(0.2))
                .frame(width: 6, height: 6)

            // Session info
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(session.name)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(relativeTime(session.lastActivity))
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.4))
                }

                if !session.path.isEmpty {
                    Text(tailPath(session.path))
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.3))
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }

            // Kill button
            Button {
                sessionToKill = session
            } label: {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.2))
            }
            .buttonStyle(.plain)

            // Attach button
            Button {
                manager.attachSession(session)
            } label: {
                Image(systemName: "arrow.right.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .buttonStyle(.plain)
        }
        .widgetCard(isActive: true)
    }

    // MARK: - Restore Banner

    private var restoreBanner: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.clockwise.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.blue.opacity(0.7))

                VStack(alignment: .leading, spacing: 1) {
                    Text("\(manager.savedSnapshots.count) saved session\(manager.savedSnapshots.count == 1 ? "" : "s")")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                    Text("Restore from before reboot")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.35))
                }

                Spacer(minLength: 0)

                Button {
                    manager.dismissSnapshots()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.3))
                }
                .buttonStyle(.plain)
            }

            // Individual snapshots
            ForEach(manager.savedSnapshots) { snapshot in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 4) {
                            Text(snapshot.name)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.white.opacity(0.7))
                                .lineLimit(1)

                            Text("\(snapshot.windowCount)W \(snapshot.paneCount)P")
                                .font(.system(size: 8))
                                .foregroundStyle(.white.opacity(0.3))
                        }
                        if !snapshot.primaryPath.isEmpty {
                            Text(tailPath(snapshot.primaryPath))
                                .font(.system(size: 9))
                                .foregroundStyle(.white.opacity(0.3))
                                .lineLimit(1)
                                .truncationMode(.head)
                        }
                    }

                    Spacer(minLength: 0)

                    Button {
                        manager.restoreSession(snapshot)
                    } label: {
                        Text("Restore")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.blue.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 5))
            }

            // Restore All button
            if manager.savedSnapshots.count > 1 {
                Button {
                    manager.restoreAllSessions()
                } label: {
                    Text("Restore All")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.blue.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(.blue.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        Group {
            if showNewSessionField {
                newSessionInput
            } else {
                Button {
                    showNewSessionField = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 10))
                        Text("New Session")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(.white.opacity(0.5))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var newSessionInput: some View {
        HStack(spacing: 6) {
            TextField("session name", text: $newSessionName)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
                .onSubmit { commitNewSession() }

            Button {
                commitNewSession()
            } label: {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.green.opacity(0.7))
            }
            .buttonStyle(.plain)
            .disabled(newSessionName.trimmingCharacters(in: .whitespaces).isEmpty)

            Button {
                showNewSessionField = false
                newSessionName = ""
            } label: {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.3))
            }
            .buttonStyle(.plain)
        }
    }

    private func commitNewSession() {
        let name = newSessionName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        manager.createSession(name: name)
        newSessionName = ""
        showNewSessionField = false
    }

    // MARK: - Empty States

    private var emptyView: some View {
        VStack(spacing: 6) {
            Image(systemName: "terminal")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.2))
            Text("No active sessions")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var notInstalledView: some View {
        VStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 20))
                .foregroundStyle(.yellow.opacity(0.5))
            Text("tmux not found")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.4))
            Text("Install via Homebrew")
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.3))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Helpers

    private func relativeTime(_ date: Date) -> String {
        let interval = Date.now.timeIntervalSince(date)

        if interval < 60 { return "active now" }
        if interval < 3600 { return "\(Int(interval / 60))m ago" }
        if interval < 86400 { return "\(Int(interval / 3600))h ago" }
        return "\(Int(interval / 86400))d ago"
    }

    /// Shows the trailing portion of a path, prefixed with "..." if truncated.
    /// e.g. "/Users/me/code/apps/web/client" → "...apps/web/client"
    private func tailPath(_ path: String, maxComponents: Int = 3) -> String {
        let components = path.split(separator: "/").map(String.init)
        if components.count <= maxComponents {
            return path
        }
        return "..." + components.suffix(maxComponents).joined(separator: "/")
    }
}
