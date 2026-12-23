import Foundation
import Observation

/// Lists crontab entries and user LaunchAgents.
@Observable
final class CronManager {

    struct ScheduledJob: Identifiable {
        let id: String
        let name: String
        let schedule: String
        let type: JobType
        var isLoaded: Bool = true

        enum JobType: String { case cron, launchAgent }
    }

    var jobs: [ScheduledJob] = []
    private var refreshTimer: Timer?

    func start() {
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var allJobs: [ScheduledJob] = []
            allJobs.append(contentsOf: Self.cronEntries())
            allJobs.append(contentsOf: Self.launchAgents())
            DispatchQueue.main.async {
                self?.jobs = allJobs
            }
        }
    }

    func toggleAgent(_ job: ScheduledJob) {
        guard job.type == .launchAgent else { return }
        let agentDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents")
        let plist = agentDir.appendingPathComponent("\(job.name).plist").path

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            if job.isLoaded {
                _ = runShell("launchctl bootout gui/\(getuid()) \(shellEscape(plist))", timeout: 5)
            } else {
                _ = runShell("launchctl bootstrap gui/\(getuid()) \(shellEscape(plist))", timeout: 5)
            }
            self?.refresh()
        }
    }

    private static func cronEntries() -> [ScheduledJob] {
        let result = runShell("crontab -l 2>/dev/null", timeout: 3)
        guard result.exit == 0 else { return [] }
        return result.output.split(separator: "\n", omittingEmptySubsequences: true)
            .filter { !$0.hasPrefix("#") }
            .enumerated()
            .map { idx, line in
                let parts = line.split(separator: " ", maxSplits: 5, omittingEmptySubsequences: true)
                let schedule = parts.prefix(5).joined(separator: " ")
                let command = parts.count > 5 ? String(parts[5]) : String(line)
                return ScheduledJob(
                    id: "cron-\(idx)",
                    name: String(command.prefix(40)),
                    schedule: schedule,
                    type: .cron
                )
            }
    }

    private static func launchAgents() -> [ScheduledJob] {
        let agentDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents")
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: agentDir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        ) else { return [] }

        // Get loaded agents
        let listResult = runShell("launchctl list 2>/dev/null", timeout: 3)
        let loadedLabels = Set(listResult.output.split(separator: "\n").compactMap { line -> String? in
            let parts = line.split(separator: "\t")
            return parts.count >= 3 ? String(parts[2]) : nil
        })

        return files.filter { $0.pathExtension == "plist" }.compactMap { url in
            let label = url.deletingPathExtension().lastPathComponent
            return ScheduledJob(
                id: "agent-\(label)",
                name: label,
                schedule: "LaunchAgent",
                type: .launchAgent,
                isLoaded: loadedLabels.contains(label)
            )
        }
    }
}
