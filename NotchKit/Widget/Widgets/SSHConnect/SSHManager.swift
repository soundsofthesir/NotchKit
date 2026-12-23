import AppKit
import Foundation
import Observation
import os

/// Parses ~/.ssh/config and manages SSH quick-connect bookmarks.
@Observable
final class SSHManager {

    struct SSHHost: Identifiable {
        let id: String
        let name: String
        let hostname: String
        let user: String?
        let port: String?
        var isConnected: Bool = false
    }

    var hosts: [SSHHost] = []
    private var refreshTimer: Timer?

    func start() {
        loadHosts()
        refreshConnections()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.refreshConnections()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func connect(_ host: SSHHost) {
        var cmd = "ssh"
        if let port = host.port, port != "22" { cmd += " -p \(port)" }
        if let user = host.user { cmd += " \(user)@\(host.hostname)" }
        else { cmd += " \(host.hostname)" }

        let terminalID = TmuxManager.resolvedTerminalBundleID(overrideKey: "sshTerminalOverride", useDefaultKey: "sshUseDefaultTerminal")
        openInTerminal(command: cmd, bundleID: terminalID)
    }

    private func openInTerminal(command: String, bundleID: String) {
        DispatchQueue.global(qos: .userInitiated).async {
            switch bundleID {
            case "com.apple.Terminal":
                Self.runAppleScript("""
                    tell application "Terminal"
                        activate
                        do script "\(Self.appleScriptEscape(command))"
                    end tell
                    """)

            case "com.googlecode.iterm2":
                Self.runAppleScript("""
                    tell application "iTerm2"
                        activate
                        create window with default profile command "\(Self.appleScriptEscape(command))"
                    end tell
                    """)

            default:
                // For all other terminals, open via .command file (reliable cross-terminal)
                guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
                    // Fall back to Terminal.app if the configured terminal can't be found
                    Self.runAppleScript("tell application \"Terminal\" to do script \"\(Self.appleScriptEscape(command))\"")
                    return
                }

                let scriptDir = FileManager.default.temporaryDirectory.appendingPathComponent("notchkit-ssh")
                try? FileManager.default.createDirectory(at: scriptDir, withIntermediateDirectories: true)
                let scriptURL = scriptDir.appendingPathComponent("ssh-\(UUID().uuidString).command")
                let script = "#!/bin/bash\n\(command)\n"

                do {
                    try script.write(to: scriptURL, atomically: true, encoding: .utf8)
                    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)
                    let config = NSWorkspace.OpenConfiguration()
                    NSWorkspace.shared.open([scriptURL], withApplicationAt: url, configuration: config)
                } catch {
                    // Last resort
                    Self.runAppleScript("tell application \"Terminal\" to do script \"\(Self.appleScriptEscape(command))\"")
                }
            }
        }
    }

    private static func appleScriptEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
         .replacingOccurrences(of: "\"", with: "\\\"")
    }

    private static func runAppleScript(_ source: String) {
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
    }

    func loadHosts() {
        let custom = UserDefaults.standard.string(forKey: "sshConfigPath") ?? ""
        let configPath = custom.isEmpty ? NSHomeDirectory() + "/.ssh/config" : custom
        guard let content = try? String(contentsOfFile: configPath, encoding: .utf8) else {
            hosts = []
            return
        }
        hosts = Self.parseConfig(content)
    }

    func refreshConnections() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = runShell("lsof -i :22 -sTCP:ESTABLISHED -P -n 2>/dev/null | grep ssh", timeout: 5)
            let connectedHosts = Set(
                result.output.split(separator: "\n").compactMap { line -> String? in
                    let parts = line.split(separator: " ", omittingEmptySubsequences: true)
                    guard let arrow = parts.first(where: { $0.contains("->") }) else { return nil }
                    return String(arrow.split(separator: "->").last?.split(separator: ":").first ?? "")
                }
            )
            DispatchQueue.main.async {
                guard let self else { return }
                for i in self.hosts.indices {
                    self.hosts[i].isConnected = connectedHosts.contains(self.hosts[i].hostname)
                }
            }
        }
    }

    static func parseConfig(_ content: String) -> [SSHHost] {
        var hosts: [SSHHost] = []
        var current: (name: String, hostname: String?, user: String?, port: String?) = ("", nil, nil, nil)

        for line in content.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }

            let parts = trimmed.split(separator: " ", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            let key = parts[0].lowercased()
            let value = parts[1].trimmingCharacters(in: .whitespaces)

            if key == "host" {
                // Save previous host
                if !current.name.isEmpty && current.name != "*" {
                    hosts.append(SSHHost(
                        id: current.name,
                        name: current.name,
                        hostname: current.hostname ?? current.name,
                        user: current.user,
                        port: current.port
                    ))
                }
                current = (value, nil, nil, nil)
            } else if key == "hostname" {
                current.hostname = value
            } else if key == "user" {
                current.user = value
            } else if key == "port" {
                current.port = value
            }
        }

        // Final host
        if !current.name.isEmpty && current.name != "*" {
            hosts.append(SSHHost(
                id: current.name,
                name: current.name,
                hostname: current.hostname ?? current.name,
                user: current.user,
                port: current.port
            ))
        }

        return hosts
    }
}
