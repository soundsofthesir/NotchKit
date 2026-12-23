import Foundation
import Observation

/// Shows top processes by CPU usage.
@Observable
final class ProcessTopManager {

    struct ProcessInfo: Identifiable {
        let id: Int  // PID
        let name: String
        let cpu: Double
        let memory: Double  // MB
    }

    var processes: [ProcessInfo] = []
    var isLoading = true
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
            let result = runShell("ps -Arcwwxo pid,pcpu,rss,comm | head -8 | tail -7", timeout: 3)
            let parsed = Self.parse(result.output)
            DispatchQueue.main.async {
                self?.processes = parsed
                self?.isLoading = false
            }
        }
    }

    func killProcess(_ pid: Int) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = runShell("kill \(pid)", timeout: 3)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self?.refresh()
            }
        }
    }

    private static func parse(_ output: String) -> [ProcessInfo] {
        output.split(separator: "\n", omittingEmptySubsequences: true).compactMap { line in
            let parts = line.trimmingCharacters(in: .whitespaces)
                .split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
                .map(String.init)
            guard parts.count >= 4,
                  let pid = Int(parts[0]),
                  let cpu = Double(parts[1]),
                  let rssKB = Double(parts[2]) else { return nil }
            let name = parts[3]
            return ProcessInfo(id: pid, name: name, cpu: cpu, memory: rssKB / 1024)
        }
    }
}
