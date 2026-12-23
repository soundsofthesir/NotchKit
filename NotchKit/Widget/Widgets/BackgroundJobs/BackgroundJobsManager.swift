import AppKit
import Foundation
import Observation

/// Monitors background jobs: screen sessions, detached processes.
@Observable
final class BackgroundJobsManager {

    struct Job: Identifiable {
        let id: String
        let name: String
        let type: JobType
        let status: String
        let pid: Int?

        enum JobType: String { case screen, dtach, nohup }
    }

    var jobs: [Job] = []
    private var refreshTimer: Timer?

    func start() {
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var allJobs: [Job] = []
            allJobs.append(contentsOf: Self.screenSessions())
            allJobs.append(contentsOf: Self.nohupJobs())
            DispatchQueue.main.async {
                self?.jobs = allJobs
            }
        }
    }

    func attachScreen(_ name: String) {
        let cmd = "screen -r \(shellEscape(name))"
        let terminalID = UserDefaults.standard.string(forKey: "tmuxTerminalBundleID") ?? "com.apple.Terminal"
        let escaped = cmd.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")

        let appName: String
        switch terminalID {
        case "com.googlecode.iterm2": appName = "iTerm2"
        default: appName = "Terminal"
        }

        let script = "tell application \"\(appName)\" to do script \"\(escaped)\""
        DispatchQueue.global(qos: .userInitiated).async {
            var error: NSDictionary?
            NSAppleScript(source: script)?.executeAndReturnError(&error)
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: terminalID) {
                NSWorkspace.shared.open(url)
            }
        }
    }

    func killJob(_ job: Job) {
        guard let pid = job.pid else { return }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            switch job.type {
            case .screen:
                _ = runShell("screen -S \(shellEscape(job.name)) -X quit", timeout: 5)
            case .dtach, .nohup:
                _ = runShell("kill \(pid)", timeout: 3)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self?.refresh()
            }
        }
    }

    private static func screenSessions() -> [Job] {
        let result = runShell("screen -ls 2>/dev/null", timeout: 3)
        return result.output.split(separator: "\n").compactMap { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.contains(".") && (trimmed.contains("Detached") || trimmed.contains("Attached")) else { return nil }
            let parts = trimmed.split(separator: "\t", omittingEmptySubsequences: true).map(String.init)
            guard !parts.isEmpty else { return nil }
            let name = parts[0]
            let status = parts.count > 1 ? parts.last!.trimmingCharacters(in: CharacterSet(charactersIn: "()")) : "Unknown"
            let pid = Int(name.split(separator: ".").first ?? "")
            return Job(id: "screen-\(name)", name: name, type: .screen, status: status, pid: pid)
        }
    }

    private static func nohupJobs() -> [Job] {
        let result = runShell("ps -eo pid,ppid,comm | awk '$2 == 1 && $3 !~ /^(\\/|com\\.)/' 2>/dev/null | head -10", timeout: 3)
        return result.output.split(separator: "\n").compactMap { line in
            let parts = line.trimmingCharacters(in: .whitespaces)
                .split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
                .map(String.init)
            guard parts.count >= 3, let pid = Int(parts[0]) else { return nil }
            let name = parts[2]
            return Job(id: "nohup-\(pid)", name: name, type: .nohup, status: "Running", pid: pid)
        }
    }
}
