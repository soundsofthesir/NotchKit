import AppKit
import Observation
import os

/// Discovers active tmux sessions and installed terminal emulators.
/// Polls `tmux list-sessions` on a timer and opens sessions in the
/// user's chosen terminal app. Optionally persists session metadata
/// so sessions can be recreated after a reboot.
@Observable
final class TmuxManager {

    // MARK: - Types

    struct TmuxSession: Identifiable, Equatable {
        let name: String
        let windows: Int
        let isAttached: Bool
        let created: Date
        let lastActivity: Date
        let lastAttached: Date?
        let path: String

        var id: String { name }
    }

    struct TerminalApp: Identifiable, Equatable, Hashable {
        let name: String
        let bundleIdentifier: String
        let url: URL

        var id: String { bundleIdentifier }
    }

    /// Snapshot of a single pane's state.
    struct PaneSnapshot: Codable, Equatable {
        let index: Int
        let path: String
        let isActive: Bool
        let command: String
    }

    /// Snapshot of a window including its layout geometry and panes.
    struct WindowSnapshot: Codable, Equatable {
        let index: Int
        let name: String
        let layout: String  // tmux layout string — directly consumable by select-layout
        let isActive: Bool
        let panes: [PaneSnapshot]
    }

    /// Full session snapshot saved to disk for restore after reboot.
    struct SessionSnapshot: Codable, Identifiable, Equatable {
        let name: String
        let windows: [WindowSnapshot]
        let savedAt: Date

        var id: String { name }
        var windowCount: Int { windows.count }
        var paneCount: Int { windows.reduce(0) { $0 + $1.panes.count } }
        var primaryPath: String { windows.first?.panes.first?.path ?? "" }
    }

    /// Programs considered safe to restart automatically on restore.
    static let restorablePrograms: Set<String> = [
        "vim", "nvim", "vi", "nano",
        "htop", "top", "btop",
        "less", "more", "man",
        "watch", "ssh", "mosh",
        "python3", "python", "node", "irb",
    ]

    // MARK: - State

    var sessions: [TmuxSession] = []
    var availableTerminals: [TerminalApp] = []
    var isTmuxInstalled: Bool = false
    var showPermissionAlert: Bool = false

    /// Saved snapshots from before the last reboot (only populated when no live sessions exist).
    var savedSnapshots: [SessionSnapshot] = []
    /// True when there are saved snapshots but no live sessions — i.e. a restore is available.
    var canRestore: Bool = false

    private var timer: Timer?
    private var tmuxPath: String?

    // MARK: - Persistence

    private static var snapshotFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("NotchKit", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("tmux-sessions.json")
    }

    // MARK: - Known Terminals

    private static let knownTerminals: [(String, String)] = [
        ("Terminal", "com.apple.Terminal"),
        ("iTerm2", "com.googlecode.iterm2"),
        ("Ghostty", "com.mitchellh.ghostty"),
        ("Alacritty", "io.alacritty"),
        ("kitty", "net.kovidgoyal.kitty"),
        ("Warp", "dev.warp.Warp-Stable"),
        ("WezTerm", "com.github.wez.wezterm"),
        ("Hyper", "co.zeit.hyper"),
        ("Rio", "com.raphael.rio"),
    ]

    // MARK: - Lifecycle

    func start() {
        discoverTmux()
        discoverTerminals()
        loadSnapshots()
        refreshSessions()
        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            self?.refreshSessions()
        }
        Logger.widget.info("TmuxManager started")
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Discovery

    private func discoverTmux() {
        let candidates = ["/opt/homebrew/bin/tmux", "/usr/local/bin/tmux", "/usr/bin/tmux"]
        for path in candidates {
            if FileManager.default.isExecutableFile(atPath: path) {
                tmuxPath = path
                isTmuxInstalled = true
                Logger.widget.info("Found tmux at \(path)")
                return
            }
        }
        isTmuxInstalled = false
        Logger.widget.info("tmux not found")
    }

    func discoverTerminals() {
        let workspace = NSWorkspace.shared
        availableTerminals = Self.knownTerminals.compactMap { name, bundleID in
            guard let url = workspace.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
            return TerminalApp(name: name, bundleIdentifier: bundleID, url: url)
        }
        Logger.widget.info("Found \(self.availableTerminals.count) terminal apps")
    }

    // MARK: - Session Refresh

    func refreshSessions() {
        guard let tmuxPath else {
            sessions = []
            return
        }

        let path = tmuxPath
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let r = Shell.run(executable: path, args: [
                "list-sessions", "-F",
                "#{session_name}|#{session_windows}|#{session_attached}|#{session_created}|#{session_activity}|#{session_last_attached}|#{pane_current_path}"
            ], timeout: 5)

            guard r.exit == 0, !r.timedOut, let self else {
                DispatchQueue.main.async { self?.sessions = [] }
                return
            }

            let parsed = r.output
                .components(separatedBy: "\n")
                .filter { !$0.isEmpty }
                .compactMap { self.parseSession($0) }

            DispatchQueue.main.async {
                self.sessions = parsed
                self.saveSnapshots()
                self.updateCanRestore()
            }
        }
    }

    private func parseSession(_ line: String) -> TmuxSession? {
        let parts = line.components(separatedBy: "|")
        guard parts.count >= 7 else { return nil }

        let name = parts[0]
        let windows = Int(parts[1]) ?? 0
        let attachedCount = Int(parts[2]) ?? 0
        let createdTS = TimeInterval(parts[3]) ?? 0
        let activityTS = TimeInterval(parts[4]) ?? 0
        let lastAttachedTS = TimeInterval(parts[5]) ?? 0
        let path = parts[6]

        return TmuxSession(
            name: name,
            windows: windows,
            isAttached: attachedCount > 0,
            created: Date(timeIntervalSince1970: createdTS),
            lastActivity: Date(timeIntervalSince1970: activityTS),
            lastAttached: lastAttachedTS > 0 ? Date(timeIntervalSince1970: lastAttachedTS) : nil,
            path: path
        )
    }

    // MARK: - Attach

    func attachSession(_ session: TmuxSession) {
        guard let tmuxPath else { return }

        let command = "\(tmuxPath) attach-session -t \(shellEscape(session.name))"
        openInTerminal(command: command, label: "attach-\(session.name)")
        Logger.widget.info("Attaching tmux session '\(session.name)'")
    }

    // MARK: - Create

    func createSession(name: String) {
        guard let tmuxPath else { return }

        let sessionName = name.trimmingCharacters(in: .whitespaces)
        guard !sessionName.isEmpty else { return }

        // Create the session detached, then attach in the terminal
        let createTask = Process()
        createTask.executableURL = URL(fileURLWithPath: tmuxPath)
        createTask.arguments = ["new-session", "-d", "-s", sessionName]
        createTask.standardOutput = FileHandle.nullDevice
        createTask.standardError = FileHandle.nullDevice

        do {
            try createTask.run()
            createTask.waitUntilExit()

            if createTask.terminationStatus == 0 {
                Logger.widget.info("Created tmux session '\(sessionName)'")
                refreshSessions()

                // Attach to it in the terminal
                let command = "\(tmuxPath) attach-session -t \(shellEscape(sessionName))"
                openInTerminal(command: command, label: "new-\(sessionName)")
            } else {
                Logger.widget.warning("Failed to create tmux session '\(sessionName)' (exit \(createTask.terminationStatus))")
            }
        } catch {
            Logger.widget.error("Failed to create tmux session: \(error.localizedDescription)")
        }
    }

    // MARK: - Kill

    func killSession(_ session: TmuxSession) {
        guard let tmuxPath else { return }

        let task = Process()
        task.executableURL = URL(fileURLWithPath: tmuxPath)
        task.arguments = ["kill-session", "-t", session.name]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice

        do {
            try task.run()
            task.waitUntilExit()

            if task.terminationStatus == 0 {
                Logger.widget.info("Killed tmux session '\(session.name)'")
                refreshSessions()
            } else {
                Logger.widget.warning("Failed to kill tmux session '\(session.name)' (exit \(task.terminationStatus))")
            }
        } catch {
            Logger.widget.error("Failed to kill tmux session: \(error.localizedDescription)")
        }
    }

    // MARK: - Session Persistence

    /// Captures full topology of all live sessions using a single `tmux list-panes -a` call.
    private func saveSnapshots() {
        guard UserDefaults.standard.bool(forKey: "tmuxPersistSessions") else { return }
        guard !sessions.isEmpty else { return }

        // One command captures every pane across all sessions.
        let format = "#{session_name}\t#{window_index}\t#{window_name}\t#{window_layout}\t#{window_active}\t#{pane_index}\t#{pane_current_path}\t#{pane_active}\t#{pane_current_command}"
        guard let output = runTmux("list-panes", "-a", "-F", format) else { return }

        // Group lines by session → window → pane.
        var sessionMap: [String: [Int: (name: String, layout: String, active: Bool, panes: [PaneSnapshot])]] = [:]

        for line in output.components(separatedBy: "\n") where !line.isEmpty {
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 9 else { continue }

            let sessionName = parts[0]
            let windowIndex = Int(parts[1]) ?? 0
            let windowName = parts[2]
            let windowLayout = parts[3]
            let windowActive = parts[4] == "1"
            let paneIndex = Int(parts[5]) ?? 0
            let panePath = parts[6]
            let paneActive = parts[7] == "1"
            let paneCommand = parts[8]

            let pane = PaneSnapshot(index: paneIndex, path: panePath, isActive: paneActive, command: paneCommand)

            if sessionMap[sessionName] == nil {
                sessionMap[sessionName] = [:]
            }
            if var window = sessionMap[sessionName]![windowIndex] {
                window.panes.append(pane)
                sessionMap[sessionName]![windowIndex] = window
            } else {
                sessionMap[sessionName]![windowIndex] = (name: windowName, layout: windowLayout, active: windowActive, panes: [pane])
            }
        }

        // Build snapshot tree.
        let now = Date()
        let snapshots: [SessionSnapshot] = sessionMap.map { sessionName, windowMap in
            let windows = windowMap.sorted(by: { $0.key < $1.key }).map { index, info in
                WindowSnapshot(
                    index: index,
                    name: info.name,
                    layout: info.layout,
                    isActive: info.active,
                    panes: info.panes.sorted(by: { $0.index < $1.index })
                )
            }
            return SessionSnapshot(name: sessionName, windows: windows, savedAt: now)
        }.sorted(by: { $0.name < $1.name })

        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .secondsSince1970
            let data = try encoder.encode(snapshots)
            try data.write(to: Self.snapshotFileURL, options: .atomic)
        } catch {
            Logger.widget.error("Failed to save tmux snapshots: \(error.localizedDescription)")
        }
    }

    /// Loads saved snapshots from disk.
    private func loadSnapshots() {
        guard UserDefaults.standard.bool(forKey: "tmuxPersistSessions") else {
            savedSnapshots = []
            canRestore = false
            return
        }

        guard FileManager.default.fileExists(atPath: Self.snapshotFileURL.path) else {
            savedSnapshots = []
            canRestore = false
            return
        }

        do {
            let data = try Data(contentsOf: Self.snapshotFileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .secondsSince1970
            savedSnapshots = try decoder.decode([SessionSnapshot].self, from: data)
        } catch {
            Logger.widget.error("Failed to load tmux snapshots: \(error.localizedDescription)")
            savedSnapshots = []
        }

        updateCanRestore()
    }

    private func updateCanRestore() {
        canRestore = sessions.isEmpty && !savedSnapshots.isEmpty
    }

    /// Recreates a session with its full window/pane topology, layout, and optionally running programs.
    func restoreSession(_ snapshot: SessionSnapshot) {
        guard tmuxPath != nil else { return }
        guard let firstWindow = snapshot.windows.first,
              let firstPane = firstWindow.panes.first else {
            Logger.widget.warning("Snapshot '\(snapshot.name)' has no windows to restore")
            return
        }

        let restorePrograms = UserDefaults.standard.bool(forKey: "tmuxRestorePrograms")

        // 1. Create the session (creates window 0 with 1 pane automatically).
        let startDir = validPath(firstPane.path)
        var createArgs = ["new-session", "-d", "-s", snapshot.name, "-x", "200", "-y", "50"]
        if let dir = startDir { createArgs += ["-c", dir] }
        guard runTmuxSuccess(createArgs) else {
            Logger.widget.warning("Failed to create session '\(snapshot.name)'")
            return
        }

        // Rename the first window.
        runTmuxSuccess(["rename-window", "-t", "\(snapshot.name):0", firstWindow.name])

        // 2. Restore each window.
        for (windowOffset, window) in snapshot.windows.enumerated() {
            let target = "\(snapshot.name):\(windowOffset)"

            if windowOffset > 0 {
                // Create additional windows.
                let dir = validPath(window.panes.first?.path ?? "")
                var args = ["new-window", "-t", snapshot.name, "-n", window.name]
                if let dir { args += ["-c", dir] }
                runTmuxSuccess(args)
            }

            // 3. Create additional panes via split-window (first pane already exists).
            for pane in window.panes.dropFirst() {
                let dir = validPath(pane.path)
                var args = ["split-window", "-t", target]
                if let dir { args += ["-c", dir] }
                runTmuxSuccess(args)
            }

            // 4. Apply the saved layout to get exact split geometry.
            runTmuxSuccess(["select-layout", "-t", target, window.layout])

            // 5. cd + optionally restart programs in each pane.
            for pane in window.panes {
                let paneTarget = "\(target).\(pane.index)"

                // cd to the saved working directory.
                if let dir = validPath(pane.path) {
                    runTmuxSuccess(["send-keys", "-t", paneTarget, "cd \(shellEscape(dir))", "Enter"])
                }

                // Restart the program if it's in the safe list.
                if restorePrograms {
                    let baseCommand = pane.command.components(separatedBy: " ").first ?? pane.command
                    if Self.restorablePrograms.contains(baseCommand) && baseCommand != "bash" && baseCommand != "zsh" && baseCommand != "fish" {
                        runTmuxSuccess(["send-keys", "-t", paneTarget, pane.command, "Enter"])
                    }
                }
            }

            // 6. Select the active pane.
            if let activePane = window.panes.first(where: { $0.isActive }) {
                runTmuxSuccess(["select-pane", "-t", "\(target).\(activePane.index)"])
            }
        }

        // 7. Select the active window.
        if let activeWindow = snapshot.windows.first(where: { $0.isActive }) {
            let activeIndex = snapshot.windows.firstIndex(where: { $0.index == activeWindow.index }) ?? 0
            runTmuxSuccess(["select-window", "-t", "\(snapshot.name):\(activeIndex)"])
        }

        Logger.widget.info("Restored tmux session '\(snapshot.name)' (\(snapshot.windowCount)W/\(snapshot.paneCount)P)")
        savedSnapshots.removeAll { $0.name == snapshot.name }
        refreshSessions()
    }

    /// Recreates all saved sessions.
    func restoreAllSessions() {
        let toRestore = savedSnapshots
        for snapshot in toRestore {
            restoreSession(snapshot)
        }
    }

    /// Clears saved snapshots (dismiss the restore offer).
    func dismissSnapshots() {
        savedSnapshots = []
        canRestore = false
        try? FileManager.default.removeItem(at: Self.snapshotFileURL)
    }

    // MARK: - Tmux Helpers

    /// Runs a tmux command and returns stdout, or nil on failure.
    @discardableResult
    private func runTmux(_ arguments: String...) -> String? {
        guard let tmuxPath else { return nil }
        let result = Shell.run(executable: tmuxPath, args: Array(arguments), timeout: 5)
        guard result.exit == 0, !result.timedOut else { return nil }
        return result.output
    }

    /// Runs a tmux command and returns true on success.
    @discardableResult
    private func runTmuxSuccess(_ arguments: [String]) -> Bool {
        guard let tmuxPath else { return false }
        let result = Shell.run(executable: tmuxPath, args: arguments, timeout: 5)
        return result.exit == 0 && !result.timedOut
    }

    /// Returns the path if it exists on disk, otherwise nil.
    private func validPath(_ path: String) -> String? {
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path) else { return nil }
        return path
    }

    // MARK: - Terminal Resolution

    /// Resolves the terminal bundle ID using the override chain:
    /// widget-specific override → global default → fallback to Terminal.app
    static func resolvedTerminalBundleID(overrideKey: String, useDefaultKey: String) -> String {
        let useDefault = UserDefaults.standard.object(forKey: useDefaultKey) == nil
            || UserDefaults.standard.bool(forKey: useDefaultKey)
        if !useDefault {
            let override = UserDefaults.standard.string(forKey: overrideKey) ?? ""
            if !override.isEmpty { return override }
        }
        // Global default
        return UserDefaults.standard.string(forKey: "defaultTerminalBundleID")
            ?? UserDefaults.standard.string(forKey: "tmuxTerminalBundleID")  // migration fallback
            ?? "com.apple.Terminal"
    }

    // MARK: - Terminal Helpers

    private func openInTerminal(command: String, label: String) {
        let selectedBundleID = Self.resolvedTerminalBundleID(overrideKey: "tmuxTerminalOverride", useDefaultKey: "tmuxUseDefaultTerminal")

        guard let terminal = availableTerminals.first(where: { $0.bundleIdentifier == selectedBundleID })
              ?? availableTerminals.first else {
            Logger.widget.warning("No terminal app available")
            return
        }

        switch terminal.bundleIdentifier {
        case "com.apple.Terminal":
            openViaAppleScript(source: """
                tell application "Terminal"
                    activate
                    do script "\(appleScriptEscape(command))"
                end tell
                """)

        case "com.googlecode.iterm2":
            openViaAppleScript(source: """
                tell application "iTerm2"
                    activate
                    create window with default profile command "\(appleScriptEscape(command))"
                end tell
                """)

        default:
            openViaCLI(terminal: terminal, command: command, label: label)
        }
    }

    // MARK: AppleScript

    private func appleScriptEscape(_ string: String) -> String {
        string.replacingOccurrences(of: "\\", with: "\\\\")
              .replacingOccurrences(of: "\"", with: "\\\"")
    }

    private func openViaAppleScript(source: String) {
        guard let script = NSAppleScript(source: source) else {
            Logger.widget.error("Failed to create AppleScript")
            return
        }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
        if let error {
            Logger.widget.error("AppleScript failed: \(error)")
        }
    }

    // MARK: CLI

    private func openViaCLI(terminal: TerminalApp, command: String, label: String) {
        guard let bundle = Bundle(url: terminal.url),
              let execURL = bundle.executableURL else {
            Logger.widget.warning("Cannot resolve executable for \(terminal.name), falling back to .command file")
            openViaCommandFile(terminal: terminal, command: command, label: label)
            return
        }

        var args: [String]
        switch terminal.bundleIdentifier {
        case "com.github.wez.wezterm":
            args = ["start", "--", "/bin/bash", "-c", command]
        case "net.kovidgoyal.kitty":
            args = ["--", "/bin/bash", "-c", command]
        default:
            args = ["-e", "/bin/bash", "-c", command]
        }

        let task = Process()
        task.executableURL = execURL
        task.arguments = args

        do {
            try task.run()
        } catch {
            Logger.widget.warning("CLI launch failed for \(terminal.name): \(error.localizedDescription)")
            showPermissionAlert = true
        }
    }

    // MARK: .command fallback

    private func openViaCommandFile(terminal: TerminalApp, command: String, label: String) {
        let scriptDir = FileManager.default.temporaryDirectory.appendingPathComponent("notchkit-tmux")
        try? FileManager.default.createDirectory(at: scriptDir, withIntermediateDirectories: true)

        let scriptURL = scriptDir.appendingPathComponent("\(label).command")
        let script = "#!/bin/bash\n\(command)\n"

        do {
            try script.write(to: scriptURL, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

            let config = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.open([scriptURL], withApplicationAt: terminal.url, configuration: config) { _, error in
                if let error {
                    Logger.widget.error("Failed to open terminal: \(error.localizedDescription)")
                }
            }
        } catch {
            Logger.widget.error("Failed to write command script: \(error.localizedDescription)")
        }
    }

    func openAppManagementSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AppManagement") {
            NSWorkspace.shared.open(url)
        }
    }

    private func shellEscape(_ string: String) -> String {
        "'" + string.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
