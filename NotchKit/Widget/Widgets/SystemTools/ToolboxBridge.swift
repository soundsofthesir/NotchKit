import Foundation
import Observation
import os

// MARK: - Shell Helpers (from Toolbox)

func runShell(_ command: String, timeout: TimeInterval = 15) -> (output: String, exit: Int32) {
    let r = Shell.run(command, timeout: timeout)
    if r.timedOut { return ("", -1) }
    return (r.output, r.exit)
}

@discardableResult
func runPrivileged(_ command: String) -> Bool {
    // Try passwordless sudo first.
    let r = Shell.run(executable: "/usr/bin/sudo", args: ["-n", "/bin/sh", "-c", command], timeout: 5)
    if r.exit == 0 { return true }

    let escaped = command.replacingOccurrences(of: "\\", with: "\\\\")
                         .replacingOccurrences(of: "\"", with: "\\\"")
    let src = "do shell script \"\(escaped)\" with administrator privileges"
    var error: NSDictionary?
    NSAppleScript(source: src)?.executeAndReturnError(&error)
    return error == nil
}

func shellEscape(_ s: String) -> String {
    "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
}

func extractCapture(_ source: String, pattern: String, lastMatch: Bool = false) -> String? {
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
    let ns = source as NSString
    let matches = regex.matches(in: source, range: NSRange(location: 0, length: ns.length))
    guard let match = (lastMatch ? matches.last : matches.first) else { return nil }
    if match.numberOfRanges > 1 {
        let range = match.range(at: 1)
        return range.location != NSNotFound ? ns.substring(with: range) : nil
    }
    return ns.substring(with: match.range)
}

// MARK: - Plugin Manifest Schema (from Toolbox)

struct ToolPluginManifest: Codable {
    let id: String
    let name: String
    let icon: String
    let description: String
    var check: ToolStatusCheck?
    var installed: ToolInstalledCheck?
    var toggle: ToolToggleConfig?
    var info: [ToolInfoExtract]?
    var display: [ToolDisplayRule]?
    var config: [ToolConfigField]?
    var onLaunch: String?
    var onSave: ToolOnSaveConfig?
    var refreshInterval: Int?

    enum CodingKeys: String, CodingKey {
        case id, name, icon, description, check, installed, toggle, info, display, config
        case onLaunch = "on_launch"
        case onSave = "on_save"
        case refreshInterval = "refresh_interval"
    }
}

struct ToolStatusCheck: Codable { let command: String; var pattern: String? }
struct ToolInstalledCheck: Codable {
    var fileExists: String?; var anyFileExists: [String]?; var message: String?
    enum CodingKeys: String, CodingKey { case fileExists = "file_exists"; case anyFileExists = "any_file_exists"; case message }
}
struct ToolToggleConfig: Codable { let on: String; let off: String; var privileged: Bool? }
struct ToolInfoExtract: Codable {
    let key: String; var command: String?; var file: String?; var pattern: String?
    var lastMatch: Bool?; var lastLine: Bool?; var trimPrefix: Int?
    enum CodingKeys: String, CodingKey { case key, command, file, pattern; case lastMatch = "last_match"; case lastLine = "last_line"; case trimPrefix = "trim_prefix" }
}
struct ToolDisplayRule: Codable { let text: String; var icon: String?; var when: String? }
struct ToolConfigField: Codable, Identifiable {
    let key: String; let label: String; let type: String
    var defaultValue: String?; var placeholder: String?; var description: String?
    var id: String { key }
    enum CodingKeys: String, CodingKey { case key, label, type, placeholder, description; case defaultValue = "default" }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        key = try c.decode(String.self, forKey: .key)
        label = try c.decode(String.self, forKey: .label)
        type = try c.decode(String.self, forKey: .type)
        placeholder = try c.decodeIfPresent(String.self, forKey: .placeholder)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        // Default can be String, Bool, or Int in the JSON
        if let s = try? c.decode(String.self, forKey: .defaultValue) { defaultValue = s }
        else if let b = try? c.decode(Bool.self, forKey: .defaultValue) { defaultValue = b ? "true" : "false" }
        else if let i = try? c.decode(Int.self, forKey: .defaultValue) { defaultValue = "\(i)" }
        else { defaultValue = nil }
    }
}
struct ToolOnSaveConfig: Codable { let script: String; var privileged: Bool?; var description: String? }

/// A timestamped snapshot of a tool's config values, for history and restore.
struct ConfigSnapshot: Codable, Identifiable {
    let date: Date
    let values: [String: String]
    var id: Date { date }
}

// MARK: - Tool Runtime

/// Lightweight runtime for a single Toolbox plugin. Computes state via shell commands.
@Observable
final class ToolRuntime: Identifiable {
    let manifest: ToolPluginManifest
    let pluginDir: URL

    var isActive = false
    var isInstalled = true
    var statusInfo: [String: String] = [:]
    var isToggling = false
    var foundPath: String?
    var configValues: [String: String] = [:]
    var configHistory: [ConfigSnapshot] = []
    var isSaving = false

    /// Tool IDs that support config history and restore.
    static let historyEnabledTools: Set<String> = ["wstunnel", "naiveproxy", "iodine"]

    var hasHistory: Bool {
        Self.historyEnabledTools.contains(manifest.id) && !configHistory.isEmpty
    }

    var id: String { manifest.id }

    init(manifest: ToolPluginManifest, pluginDir: URL) {
        self.manifest = manifest
        self.pluginDir = pluginDir
        loadConfig()
        loadHistory()
    }

    // MARK: - Config Persistence

    private var configFileURL: URL { pluginDir.appendingPathComponent("config.json") }
    private var historyFileURL: URL { pluginDir.appendingPathComponent("config_history.json") }
    private static let maxHistoryEntries = 20

    /// Loads config values: manifest defaults first, then overrides from config.json.
    func loadConfig() {
        var values: [String: String] = [:]
        for field in manifest.config ?? [] {
            if let def = field.defaultValue { values[field.key] = def }
        }
        if let data = try? Data(contentsOf: configFileURL),
           let saved = try? JSONDecoder().decode([String: String].self, from: data) {
            for (key, value) in saved { values[key] = value }
        }
        configValues = values
    }

    // MARK: - Config History

    private func loadHistory() {
        guard Self.historyEnabledTools.contains(manifest.id) else { return }
        guard let data = try? Data(contentsOf: historyFileURL),
              let snapshots = try? JSONDecoder().decode([ConfigSnapshot].self, from: data) else { return }
        configHistory = snapshots
    }

    /// Appends the current config as a snapshot before overwriting with new values.
    private func appendHistory() {
        guard Self.historyEnabledTools.contains(manifest.id) else { return }
        // Don't save a duplicate if values haven't changed
        if let latest = configHistory.first, latest.values == configValues { return }

        let snapshot = ConfigSnapshot(date: Date(), values: configValues)
        configHistory.insert(snapshot, at: 0)
        // Cap history size
        if configHistory.count > Self.maxHistoryEntries {
            configHistory = Array(configHistory.prefix(Self.maxHistoryEntries))
        }
        if let data = try? JSONEncoder().encode(configHistory) {
            try? data.write(to: historyFileURL, options: .atomic)
        }
    }

    /// Deletes a single history entry.
    func deleteSnapshot(_ snapshot: ConfigSnapshot) {
        configHistory.removeAll { $0.date == snapshot.date }
        if let data = try? JSONEncoder().encode(configHistory) {
            try? data.write(to: historyFileURL, options: .atomic)
        }
    }

    /// Clears all config history for this tool.
    func clearHistory() {
        configHistory.removeAll()
        try? FileManager.default.removeItem(at: historyFileURL)
    }

    /// Saves current config values to config.json and runs the onSave script if defined.
    func saveConfig() {
        guard !isSaving else { return }
        isSaving = true

        // Snapshot the previous config before overwriting
        appendHistory()

        // Write config.json
        if let data = try? JSONEncoder().encode(configValues) {
            try? data.write(to: configFileURL, options: .atomic)
        }

        // Run onSave script if defined
        if let onSave = manifest.onSave {
            let scriptPath = pluginDir.appendingPathComponent(onSave.script).path
            guard FileManager.default.fileExists(atPath: scriptPath) else {
                isSaving = false
                return
            }
            let cmd = resolveTemplate("/bin/sh \(shellEscape(scriptPath))")
            let privileged = onSave.privileged == true

            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                if privileged { runPrivileged(cmd) } else { _ = runShell(cmd, timeout: 30) }
                DispatchQueue.main.async {
                    self?.isSaving = false
                    self?.refresh()
                }
            }
        } else {
            isSaving = false
            refresh()
        }
    }

    func refresh() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let state = self.computeState()
            DispatchQueue.main.async {
                self.isActive = state.active
                self.isInstalled = state.installed
                self.statusInfo = state.info
                self.foundPath = state.foundPath
            }
        }
    }

    func toggle() {
        guard let tc = manifest.toggle, !isToggling else { return }
        let cmd = isActive ? tc.off : tc.on
        let resolved = resolveTemplate(cmd)
        let privileged = tc.privileged == true

        isToggling = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            if privileged { runPrivileged(resolved) } else { _ = runShell(resolved, timeout: 30) }
            guard let self else { return }
            let state = self.computeState()
            DispatchQueue.main.async {
                self.isActive = state.active
                self.statusInfo = state.info
                self.isToggling = false
            }
        }
    }

    private struct ComputedState {
        var active = false; var installed = true
        var info: [String: String] = [:]; var foundPath: String?
    }

    private func computeState() -> ComputedState {
        var state = ComputedState()

        if let check = manifest.installed {
            if let path = check.fileExists {
                state.installed = FileManager.default.fileExists(atPath: path)
                state.foundPath = state.installed ? path : nil
            } else if let paths = check.anyFileExists {
                state.foundPath = paths.first { FileManager.default.fileExists(atPath: $0) }
                state.installed = state.foundPath != nil
            }
        }

        if let sc = manifest.check {
            let result = runShell(sc.command, timeout: 5)
            if let pattern = sc.pattern {
                state.active = result.output.range(of: pattern, options: .regularExpression) != nil
            } else {
                state.active = result.exit == 0
            }
        }

        for rule in manifest.info ?? [] {
            var source = ""
            if let cmd = rule.command { source = runShell(cmd, timeout: 5).output }
            else if let file = rule.file { source = (try? String(contentsOfFile: file, encoding: .utf8)) ?? "" }

            if rule.lastLine == true {
                if let last = source.split(separator: "\n", omittingEmptySubsequences: true).last {
                    var s = String(last)
                    if let trim = rule.trimPrefix, s.count > trim { s = String(s.dropFirst(trim)) }
                    state.info[rule.key] = s
                }
            } else if let pattern = rule.pattern {
                if let value = extractCapture(source, pattern: pattern, lastMatch: rule.lastMatch ?? false) {
                    state.info[rule.key] = value
                }
            } else {
                let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { state.info[rule.key] = trimmed }
            }
        }

        return state
    }

    private func resolveTemplate(_ template: String) -> String {
        var result = template
        for (key, value) in configValues {
            result = result.replacingOccurrences(of: "{{config.\(key)}}", with: shellEscape(value))
        }
        for (key, value) in statusInfo {
            result = result.replacingOccurrences(of: "{{info.\(key)}}", with: shellEscape(value))
        }
        if let fp = foundPath {
            result = result.replacingOccurrences(of: "{{found_path}}", with: shellEscape(fp))
        }
        return result
    }

    func renderText(_ template: String) -> String {
        var result = template
        for (key, value) in configValues {
            result = result.replacingOccurrences(of: "{{config.\(key)}}", with: value)
        }
        for (key, value) in statusInfo {
            result = result.replacingOccurrences(of: "{{info.\(key)}}", with: value)
        }
        return result
    }

    func shouldShow(rule: ToolDisplayRule) -> Bool {
        guard let when = rule.when else { return true }
        switch when {
        case "active": return isActive
        case "inactive": return !isActive
        case "always": return true
        case "!enabled": return !isInstalled
        default:
            if when.hasPrefix("info.") {
                let key = String(when.dropFirst(5))
                return statusInfo[key] != nil && !statusInfo[key]!.isEmpty
            }
            return true
        }
    }
}

// MARK: - Tool Plugin Loader

/// Discovers and loads Toolbox plugins from the shared plugins directory.
/// All public methods must be called on the main thread (enforced by @Observable + SwiftUI).
@Observable
final class ToolboxManager {

    var tools: [ToolRuntime] = []
    private var refreshTimer: Timer?
    private var startCount = 0

    static var pluginsDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Toolbox/plugins", isDirectory: true)
    }

    /// Reference-counted start — multiple widgets share one manager, so only
    /// the first call creates the timer and the last stop destroys it.
    func start() {
        startCount += 1
        guard startCount == 1 else { return }
        scan()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.refreshAll()
        }
        Logger.widget.info("ToolboxManager started with \(self.tools.count) tools")
    }

    func stop() {
        startCount = max(0, startCount - 1)
        guard startCount == 0 else { return }
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func scan() {
        let dir = Self.pluginsDirectory
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        ) else {
            tools = []
            return
        }

        tools = contents.compactMap { url -> ToolRuntime? in
            let manifest = url.appendingPathComponent("plugin.json")
            guard let data = try? Data(contentsOf: manifest),
                  let plugin = try? JSONDecoder().decode(ToolPluginManifest.self, from: data) else {
                return nil
            }
            return ToolRuntime(manifest: plugin, pluginDir: url)
        }

        refreshAll()
    }

    func refreshAll() {
        for tool in tools { tool.refresh() }
    }

    /// Whether a tool matching the given ID substring is currently active.
    func isToolActive(idContaining substring: String) -> Bool {
        tools.contains { $0.manifest.id.localizedCaseInsensitiveContains(substring) && $0.isActive }
    }

    // MARK: - Tool Categories

    /// Tool IDs claimed by the dedicated Proxy widget.
    static let proxyToolIDs: Set<String> = ["wstunnel", "naiveproxy", "iodine", "shadowsocks", "v2ray", "trojan"]

    /// Tool IDs claimed by the dedicated Tailscale widget.
    static let tailscaleToolIDs: Set<String> = ["tailscale"]

    /// Tool IDs claimed by the dedicated Hotspot widget.
    static let hotspotToolIDs: Set<String> = ["auto-hotspot"]

    /// Tool IDs claimed by QuickToggles (managed natively, not via Toolbox).
    static let nosleepToolIDs: Set<String> = ["nosleep"]

    /// All tool IDs that have been extracted into dedicated widgets.
    static var claimedToolIDs: Set<String> {
        proxyToolIDs.union(tailscaleToolIDs).union(hotspotToolIDs).union(nosleepToolIDs)
    }

    /// Tools filtered to a specific set of IDs.
    func tools(matching ids: Set<String>) -> [ToolRuntime] {
        tools.filter { ids.contains($0.manifest.id) }
    }

    /// Tools excluding all IDs claimed by dedicated widgets.
    var unclaimedTools: [ToolRuntime] {
        tools.filter { !Self.claimedToolIDs.contains($0.manifest.id) }
    }
}
