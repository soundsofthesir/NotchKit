import Foundation
import Observation

/// Monitors outdated Homebrew packages.
@Observable
final class HomebrewManager {

    struct OutdatedPackage: Identifiable {
        let id: String
        let name: String
        let currentVersion: String
        let latestVersion: String
        var isUpgrading = false
    }

    var packages: [OutdatedPackage] = []
    var isBrewAvailable = false
    var isRefreshing = false
    private var refreshTimer: Timer?

    /// Resolved path to the `brew` binary. GUI apps don't inherit the user's
    /// shell PATH, so we check both known Homebrew install locations.
    static let brewPath: String? = {
        for path in ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"] {
            if FileManager.default.isExecutableFile(atPath: path) { return path }
        }
        return nil
    }()

    func start() {
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true
        let brew = Self.brewPath
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let available = brew != nil
            var parsed: [OutdatedPackage] = []
            if let brew {
                let result = runShell("\(brew) outdated --verbose 2>/dev/null", timeout: 30)
                parsed = Self.parse(result.output)
            }
            DispatchQueue.main.async {
                self?.isBrewAvailable = available
                self?.packages = parsed
                self?.isRefreshing = false
            }
        }
    }

    func upgrade(_ name: String) {
        guard let brew = Self.brewPath else { return }
        if let idx = packages.firstIndex(where: { $0.name == name }) {
            packages[idx].isUpgrading = true
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = runShell("\(brew) upgrade \(shellEscape(name))", timeout: 120)
            self?.refresh()
        }
    }

    func upgradeAll() {
        guard let brew = Self.brewPath else { return }
        for i in packages.indices { packages[i].isUpgrading = true }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = runShell("\(brew) upgrade", timeout: 300)
            self?.refresh()
        }
    }

    private static func parse(_ output: String) -> [OutdatedPackage] {
        // Format: "package (current) < latest" or "package (current) != latest"
        output.split(separator: "\n", omittingEmptySubsequences: true).compactMap { line in
            let s = String(line)
            // Try "name (current) < latest" format
            guard let parenOpen = s.firstIndex(of: "("),
                  let parenClose = s.firstIndex(of: ")") else { return nil }
            let name = String(s[s.startIndex..<parenOpen]).trimmingCharacters(in: .whitespaces)
            let current = String(s[s.index(after: parenOpen)..<parenClose])
            let rest = String(s[s.index(after: parenClose)...]).trimmingCharacters(in: .whitespaces)
            let latest = rest.replacingOccurrences(of: "< ", with: "")
                             .replacingOccurrences(of: "!= ", with: "")
                             .trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { return nil }
            return OutdatedPackage(id: name, name: name, currentVersion: current, latestVersion: latest)
        }
    }
}
