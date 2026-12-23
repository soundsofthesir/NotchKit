import SwiftUI

struct GitView: View {

    @Environment(GitManager.self) private var manager
    @State private var commitMessage = ""

    var body: some View {
        let s = manager.status

        if manager.isLoading {
            SkeletonView(rows: 5)
        } else if !s.isRepo {
            VStack(spacing: 6) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 21))
                    .foregroundStyle(.white.opacity(0.3))
                Text("No git repo")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.4))
                Text("Set a path in widget settings")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.25))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 0) {
                // Header: repo + branch + stats
                headerSection(s)
                    .padding(.horizontal, 8)
                    .padding(.top, 6)
                    .padding(.bottom, 4)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(manager.repoName), branch \(s.branch.isEmpty ? "HEAD" : s.branch), \(s.modified) modified, \(s.staged) staged, \(s.untracked) untracked")

                Divider().opacity(0.15)

                // Scrollable content: changed files + recent commits
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        if !s.changedFiles.isEmpty {
                            changedFilesSection(s.changedFiles)
                        }

                        if !s.recentCommits.isEmpty {
                            recentCommitsSection(s.recentCommits)
                        }

                        if s.changedFiles.isEmpty && s.recentCommits.isEmpty {
                            Text("Working tree clean")
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.3))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                }

                Divider().opacity(0.15)

                // Commit message bar (shown when there are staged changes)
                commitBar(s)

                // Actions bar
                actionsBar(s)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Header

    @ViewBuilder
    private func headerSection(_ s: GitManager.RepoStatus) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                // Repo + branch
                HStack(spacing: 4) {
                    Text(manager.repoName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.4))
                    Image(systemName: "arrow.triangle.branch")
                        .font(.system(size: 8))
                        .foregroundStyle(.white.opacity(0.4))
                    Text(s.branch.isEmpty ? "HEAD" : s.branch)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                }

                // Stats row
                HStack(spacing: 6) {
                    if s.hasRemote {
                        statBadge(s.ahead, icon: "arrow.up", color: s.ahead > 0 ? .green : .secondary)
                        statBadge(s.behind, icon: "arrow.down", color: s.behind > 0 ? .orange : .secondary)
                    }
                    statBadge(s.staged, icon: "plus.circle", color: s.staged > 0 ? .green : .secondary)
                    statBadge(s.modified, icon: "pencil.circle", color: s.modified > 0 ? .yellow : .secondary)
                    statBadge(s.untracked, icon: "questionmark.circle", color: s.untracked > 0 ? .red : .secondary)
                }
            }
            Spacer()
        }
    }

    private func statBadge(_ count: Int, icon: String, color: Color) -> some View {
        HStack(spacing: 1) {
            Image(systemName: icon)
                .font(.system(size: 7))
            Text("\(count)")
                .font(.system(size: 9, weight: .medium).monospacedDigit())
        }
        .foregroundStyle(color.opacity(0.7))
    }

    // MARK: - Changed Files

    @ViewBuilder
    private func changedFilesSection(_ files: [GitManager.ChangedFile]) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("CHANGES")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.white.opacity(0.2))
                .padding(.bottom, 2)

            ForEach(files.prefix(8)) { file in
                HStack(spacing: 4) {
                    Image(systemName: file.status.icon)
                        .font(.system(size: 8))
                        .foregroundStyle(fileColor(file.status))
                        .frame(width: 10)

                    Text(shortenPath(file.path))
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                        .truncationMode(.head)
                }
                .padding(.vertical, 1)
            }

            if files.count > 8 {
                Text("+\(files.count - 8) more")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.25))
                    .padding(.top, 1)
            }
        }
        .padding(.bottom, 6)
    }

    private func fileColor(_ status: GitManager.ChangedFile.FileStatus) -> Color {
        switch status.color {
        case "green":  .green.opacity(0.7)
        case "yellow": .yellow.opacity(0.7)
        case "red":    .red.opacity(0.7)
        default:       .secondary
        }
    }

    private func shortenPath(_ path: String) -> String {
        // Show just filename for short paths, or last two components for longer ones
        let components = path.split(separator: "/")
        if components.count <= 2 { return path }
        return components.suffix(2).joined(separator: "/")
    }

    // MARK: - Recent Commits

    @ViewBuilder
    private func recentCommitsSection(_ commits: [GitManager.RecentCommit]) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("RECENT")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.white.opacity(0.2))
                .padding(.bottom, 2)

            ForEach(commits.prefix(5)) { commit in
                HStack(spacing: 4) {
                    Text(commit.hash)
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundStyle(.blue.opacity(0.5))
                        .frame(width: 42, alignment: .leading)

                    Text(commit.message)
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.5))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(commit.ago)
                        .font(.system(size: 8))
                        .foregroundStyle(.white.opacity(0.2))
                        .lineLimit(1)
                        .layoutPriority(-1)
                }
                .padding(.vertical, 1)
            }
        }
    }

    // MARK: - Commit Bar

    @ViewBuilder
    private func commitBar(_ s: GitManager.RepoStatus) -> some View {
        if s.staged > 0 {
            HStack(spacing: 4) {
                Image(systemName: "text.bubble")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.3))

                TextField("Commit message…", text: $commitMessage)
                    .textFieldStyle(.plain)
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.8))

                Button {
                    guard !commitMessage.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    manager.commit(message: commitMessage)
                    commitMessage = ""
                } label: {
                    Text("Commit")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(commitMessage.isEmpty ? .white.opacity(0.2) : .green.opacity(0.8))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 3).fill(.white.opacity(0.05)))
                }
                .buttonStyle(.plain)
                .disabled(commitMessage.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
        }
    }

    // MARK: - Actions Bar

    @ViewBuilder
    private func actionsBar(_ s: GitManager.RepoStatus) -> some View {
        HStack(spacing: 4) {
            actionButton("Stage", icon: "plus") { manager.stageAll() }
            actionButton("Stash", icon: "tray.and.arrow.down") { manager.stash() }
            if s.hasRemote {
                actionButton("Pull", icon: "arrow.down") { manager.pull() }
                actionButton("Push", icon: "arrow.up") { manager.push() }
            }
        }
    }

    private func actionButton(_ label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Image(systemName: icon)
                    .font(.system(size: 9))
                Text(label)
                    .font(.system(size: 7))
            }
            .foregroundStyle(.white.opacity(0.5))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.05)))
        }
        .buttonStyle(.plain)
    }
}
