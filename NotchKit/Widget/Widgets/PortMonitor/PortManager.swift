import Foundation
import Observation

/// Monitors listening TCP ports via lsof.
@Observable
final class PortManager {

    struct ListeningPort: Identifiable {
        let id: String
        let port: Int
        let processName: String
        let pid: Int
    }

    var ports: [ListeningPort] = []
    private var refreshTimer: Timer?

    func start() {
        refresh()
        let interval = UserDefaults.standard.object(forKey: "portRefreshInterval") != nil
            ? Double(UserDefaults.standard.integer(forKey: "portRefreshInterval")) : 3
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let minPort = UserDefaults.standard.integer(forKey: "portMinDisplay")
            let result = runShell("lsof -iTCP -sTCP:LISTEN -P -n 2>/dev/null | tail -n +2", timeout: 5)
            let parsed = Self.parse(result.output).filter { $0.port >= minPort }
            DispatchQueue.main.async {
                self?.ports = parsed
            }
        }
    }

    func killProcess(_ pid: Int) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = runShell("kill \(pid)", timeout: 5)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self?.refresh()
            }
        }
    }

    private static func parse(_ output: String) -> [ListeningPort] {
        var seen = Set<Int>()
        return output.split(separator: "\n", omittingEmptySubsequences: true).compactMap { line in
            let parts = line.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            guard parts.count >= 9 else { return nil }
            let name = parts[0]
            guard let pid = Int(parts[1]) else { return nil }
            // Parse port from the address field (e.g., "*:3000" or "127.0.0.1:8080")
            let addrField = parts[8]
            guard let colonIdx = addrField.lastIndex(of: ":"),
                  let port = Int(addrField[addrField.index(after: colonIdx)...]) else { return nil }
            guard !seen.contains(port) else { return nil }
            seen.insert(port)
            return ListeningPort(id: "\(pid)-\(port)", port: port, processName: name, pid: pid)
        }.sorted { $0.port < $1.port }
    }
}
