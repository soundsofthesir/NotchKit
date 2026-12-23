import Foundation
import Observation
import os

/// Manages Docker container state by polling `docker ps`.
@Observable
final class DockerManager {

    struct Container: Identifiable {
        let id: String
        let name: String
        let image: String
        let status: String
        let ports: String
        let state: String // running, exited, paused, etc.

        var isRunning: Bool { state == "running" }
    }

    var containers: [Container] = []
    var isDockerAvailable = false
    var isLoading = true
    var error: String?
    private var refreshTimer: Timer?

    func start() {
        refresh()
        let interval = UserDefaults.standard.object(forKey: "dockerRefreshInterval") != nil
            ? Double(UserDefaults.standard.integer(forKey: "dockerRefreshInterval")) : 5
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
            let showStopped = UserDefaults.standard.object(forKey: "dockerShowStopped") != nil
                ? UserDefaults.standard.bool(forKey: "dockerShowStopped") : true
            let format = "{{.ID}}|{{.Names}}|{{.Image}}|{{.Status}}|{{.Ports}}|{{.State}}"
            let cmd = showStopped ? "docker ps -a --format '\(format)'" : "docker ps --format '\(format)'"
            let result = runShell(cmd, timeout: 5)
            let available = result.exit == 0
            let parsed = Self.parse(result.output)
            DispatchQueue.main.async {
                self?.isDockerAvailable = available
                self?.containers = parsed
                self?.isLoading = false
                self?.error = available ? nil : "Docker not available"
            }
        }
    }

    func stopContainer(_ id: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = runShell("docker stop \(shellEscape(id))", timeout: 15)
            self?.refresh()
        }
    }

    func startContainer(_ id: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = runShell("docker start \(shellEscape(id))", timeout: 15)
            self?.refresh()
        }
    }

    func restartContainer(_ id: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = runShell("docker restart \(shellEscape(id))", timeout: 15)
            self?.refresh()
        }
    }

    func removeContainer(_ id: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = runShell("docker rm -f \(shellEscape(id))", timeout: 15)
            self?.refresh()
        }
    }

    private static func parse(_ output: String) -> [Container] {
        output.split(separator: "\n", omittingEmptySubsequences: true).compactMap { line in
            let parts = String(line).components(separatedBy: "|")
            guard parts.count >= 6 else { return nil }
            return Container(
                id: String(parts[0].prefix(12)),
                name: parts[1],
                image: parts[2],
                status: parts[3],
                ports: parts[4],
                state: parts[5]
            )
        }
    }
}
