import SwiftUI

struct GitSettings: View {

    @Environment(GitManager.self) private var manager
    @AppStorage("gitRepoPath") private var repoPath: String = ""

    var body: some View {
        Form {
            Section("Repository") {
                // Quick-switch from discovered repos
                if !manager.discoveredRepos.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Discovered Repos")
                            .font(.callout)
                        ForEach(manager.discoveredRepos, id: \.self) { path in
                            repoRow(path)
                        }
                    }
                }

                // Manual path entry
                VStack(alignment: .leading, spacing: 4) {
                    Text("Custom Path")
                        .font(.callout)
                    HStack(spacing: 6) {
                        TextField("Leave empty for auto-detect", text: $repoPath)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))

                        Button("Browse...") {
                            let panel = NSOpenPanel()
                            panel.canChooseFiles = false
                            panel.canChooseDirectories = true
                            panel.allowsMultipleSelection = false
                            if panel.runModal() == .OK, let url = panel.url {
                                repoPath = url.path
                                manager.repoPath = url.path
                            }
                        }
                        .font(.system(size: 11))
                    }
                }

                if !repoPath.isEmpty {
                    Button("Clear (use auto-detect)") {
                        repoPath = ""
                        manager.repoPath = ""
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                }

                Text("Auto-detect picks the most recently modified git repo from ~/projects, ~/Developer, ~/Code, ~/repos, ~/src, and ~/Documents.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button("Rescan") {
                    manager.scanRepos()
                }
                .font(.system(size: 11))
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private func repoRow(_ path: String) -> some View {
        let name = URL(fileURLWithPath: path).lastPathComponent
        let isSelected = manager.resolvedPath == path

        Button {
            manager.selectRepo(path)
            repoPath = path
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 12))
                    .foregroundStyle(isSelected ? .blue : .secondary)

                VStack(alignment: .leading, spacing: 1) {
                    Text(name)
                        .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                    Text(shortenPath(path))
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }

                Spacer()
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
    }

    private func shortenPath(_ path: String) -> String {
        path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
    }
}
