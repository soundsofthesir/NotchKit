import AppKit
import Foundation
import Observation

/// Monitors git status for a configured or auto-detected repository.
@Observable
final class GitManager {

    struct ChangedFile: Identifiable {
        let id: String   // file path
        let path: String
        let status: FileStatus

        enum FileStatus: String {
            case staged = "S"
            case modified = "M"
            case untracked = "?"
            case deleted = "D"
            case added = "A"

            var color: String {
                switch self {
                case .staged, .added: "green"
                case .modified:       "yellow"
                case .untracked:      "red"
                case .deleted:        "red"
                }
            }

            var icon: String {
                switch self {
                case .staged:    "plus.circle.fill"
                case .added:     "plus.circle.fill"
                case .modified:  "pencil.circle.fill"
                case .untracked: "questionmark.circle"
                case .deleted:   "minus.circle.fill"
                }
            }
        }
    }

    struct RecentCommit: Identifiable {
        let id: String   // hash
        let hash: String
        let message: String
        let ago: String
    }

    struct RepoStatus {
        var path: String = ""
        var branch: String = ""
        var ahead: Int = 0
        var behind: Int = 0
        var staged: Int = 0
        var modified: Int = 0
        var untracked: Int = 0
        var isRepo: Bool = false
        var hasRemote: Bool = false
        var changedFiles: [ChangedFile] = []
        var recentCommits: [RecentCommit] = []
        var lastCommitMessage: String = ""
    }

    var status = RepoStatus()
    var isLoading = true

    /// All discovered git repos, sorted by most recently modified.
    var discoveredRepos: [String] = []

    private var refreshTimer: Timer?

    var repoPath: String {
        get { UserDefaults.standard.string(forKey: "gitRepoPath") ?? "" }
        set {
            UserDefaults.standard.set(newValue, forKey: "gitRepoPath")
            refresh()
        }
    }

    /// The short display name for the currently tracked repo.
    var repoName: String {
        let path = status.path
        if path.isEmpty { return "No repo" }
        return URL(fileURLWithPath: path).lastPathComponent
    }

    func start() {
        scanRepos()
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let path = self.resolvedPath
            let newStatus = Self.computeStatus(at: path)
            DispatchQueue.main.async {
                self.status = newStatus
                self.isLoading = false
            }
        }
    }

    /// Select a repo from the discovered list.
    func selectRepo(_ path: String) {
        repoPath = path
    }

    var resolvedPath: String {
        if !repoPath.isEmpty { return repoPath }
        return discoveredRepos.first ?? ""
    }

    // MARK: - Repo Discovery

    /// Scans common developer directories for git repos, sorted by recency.
    func scanRepos() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let repos = Self.discoverGitRepos()
            DispatchQueue.main.async {
                self?.discoveredRepos = repos
            }
        }
    }

    private static func discoverGitRepos() -> [String] {
        let home = NSHomeDirectory()
        // Never auto-scan TCC-protected folders (Desktop, Documents, Downloads):
        // listing them from a background scan raises a "would like to access
        // files in your Desktop folder" prompt the user never asked for. Repos
        // there can still be picked explicitly in Git settings.
        let candidates = [
            "\(home)/projects", "\(home)/Projects",
            "\(home)/Developer", "\(home)/dev",
            "\(home)/Code", "\(home)/code",
            "\(home)/repos", "\(home)/src",
        ]

        let fm = FileManager.default
        var repos: [(path: String, date: Date)] = []

        for dir in candidates {
            guard let contents = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in contents {
                let full = "\(dir)/\(name)"
                let gitDir = "\(full)/.git"
                guard fm.fileExists(atPath: gitDir) else { continue }
                let mod = (try? fm.attributesOfItem(atPath: gitDir))?[.modificationDate] as? Date ?? .distantPast
                repos.append((full, mod))
            }
        }

        return repos.sorted { $0.date > $1.date }.map(\.path)
    }

    func pull() {
        runGitAsync("git pull")
    }

    func push() {
        runGitAsync("git push")
    }

    func commit(message: String) {
        let escaped = message.replacingOccurrences(of: "'", with: "'\\''")
        runGitAsync("git commit -m '\(escaped)'")
    }

    func stash() {
        runGitAsync("git stash")
    }

    func stageAll() {
        runGitAsync("git add -A")
    }

    private func runGitAsync(_ command: String) {
        let path = resolvedPath
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = runShell("cd \(shellEscape(path)) && \(command)", timeout: 30)
            self?.refresh()
        }
    }

    private static func computeStatus(at path: String) -> RepoStatus {
        var s = RepoStatus()
        guard !path.isEmpty else { return s }
        s.path = path

        let check = runShell("cd \(shellEscape(path)) && git rev-parse --is-inside-work-tree 2>/dev/null", timeout: 3)
        s.isRepo = check.output.trimmingCharacters(in: .whitespacesAndNewlines) == "true"
        guard s.isRepo else { return s }

        // Branch
        let branch = runShell("cd \(shellEscape(path)) && git branch --show-current 2>/dev/null", timeout: 3)
        s.branch = branch.output.trimmingCharacters(in: .whitespacesAndNewlines)

        // Ahead/behind
        let ab = runShell("cd \(shellEscape(path)) && git rev-list --left-right --count HEAD...@{upstream} 2>/dev/null", timeout: 3)
        let parts = ab.output.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "\t")
        if parts.count == 2 {
            s.ahead = Int(parts[0]) ?? 0
            s.behind = Int(parts[1]) ?? 0
            s.hasRemote = true
        }

        // Status counts + changed files
        let st = runShell("cd \(shellEscape(path)) && git status --porcelain 2>/dev/null", timeout: 3)
        for line in st.output.split(separator: "\n") {
            guard line.count >= 3 else { continue }
            let x = line[line.startIndex]
            let y = line[line.index(line.startIndex, offsetBy: 1)]
            let filePath = String(line.dropFirst(3))

            if x != " " && x != "?" { s.staged += 1 }
            if y == "M" || y == "D" { s.modified += 1 }
            if x == "?" { s.untracked += 1 }

            let status: ChangedFile.FileStatus
            if x == "?" { status = .untracked }
            else if x == "A" || (x != " " && y == " ") { status = .staged }
            else if y == "D" || x == "D" { status = .deleted }
            else { status = .modified }

            s.changedFiles.append(ChangedFile(id: filePath, path: filePath, status: status))
        }

        // Recent commits
        let log = runShell("cd \(shellEscape(path)) && git log --oneline --format='%h\t%s\t%cr' -5 2>/dev/null", timeout: 3)
        for line in log.output.split(separator: "\n") {
            let parts = line.split(separator: "\t", maxSplits: 2)
            guard parts.count >= 2 else { continue }
            let hash = String(parts[0])
            let message = String(parts[1])
            let ago = parts.count > 2 ? String(parts[2]) : ""
            s.recentCommits.append(RecentCommit(id: hash, hash: hash, message: message, ago: ago))
        }

        if let first = s.recentCommits.first {
            s.lastCommitMessage = first.message
        }

        return s
    }
}
