import AppKit
import Observation
import os

// MARK: - Toggle Item Definition

/// Describes a single stateful toggle available in Quick Toggles.
/// Every item is a real on/off toggle — no shortcuts to System Settings.
enum QuickToggleID: String, CaseIterable, Identifiable, Codable {
    case darkMode     = "darkMode"
    case caffeinate   = "caffeinate"
    case nosleep      = "nosleep"
    case wifi         = "wifi"
    case bluetooth    = "bluetooth"
    case stageManager = "stageManager"
    case hiddenFiles  = "hiddenFiles"
    case lowPower     = "lowPower"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .darkMode:     "Dark Mode"
        case .caffeinate:   "Caffeine"
        case .nosleep:      "Nosleep"
        case .wifi:         "WiFi"
        case .bluetooth:    "Bluetooth"
        case .stageManager: "Stage Mgr"
        case .hiddenFiles:  "Hidden"
        case .lowPower:     "Low Power"
        }
    }

    var icon: String {
        switch self {
        case .darkMode:     "moon.fill"
        case .caffeinate:   "cup.and.saucer.fill"
        case .nosleep:      "lock.open.display"
        case .wifi:         "wifi"
        case .bluetooth:    "wave.3.right"
        case .stageManager: "squares.leading.rectangle"
        case .hiddenFiles:  "eye.slash"
        case .lowPower:     "leaf"
        }
    }

    var tint: String {
        switch self {
        case .nosleep:   "orange"
        case .lowPower:  "green"
        default:         "blue"
        }
    }

    var description: String {
        switch self {
        case .darkMode:     "Toggle between light and dark appearance."
        case .caffeinate:   "Prevent idle and display sleep while the lid is open."
        case .nosleep:      "Keep the Mac awake even when the lid is closed."
        case .wifi:         "Turn WiFi on or off."
        case .bluetooth:    "Turn Bluetooth on or off."
        case .stageManager: "Toggle Stage Manager window organization."
        case .hiddenFiles:  "Show or hide hidden files (dotfiles) in Finder."
        case .lowPower:     "Toggle Low Power Mode to save battery."
        }
    }

    /// Default order — all toggles enabled.
    static let defaultOrder: [QuickToggleID] = [
        .darkMode, .caffeinate, .nosleep, .wifi, .bluetooth,
        .stageManager, .hiddenFiles, .lowPower,
    ]
}

// MARK: - Manager

/// Manages system toggle states for Quick Toggles.
@Observable
final class QuickTogglesManager {

    // MARK: - Observable State

    var isDarkMode: Bool = false
    var isCaffeinated: Bool = false
    var isNosleep: Bool = false
    var isWifiOn: Bool = true
    var isBluetoothOn: Bool = true
    var isStageManager: Bool = false
    var isHiddenFiles: Bool = false
    var isLowPower: Bool = false

    /// Ordered list of enabled toggle IDs, persisted to UserDefaults.
    var enabledToggles: [QuickToggleID] = QuickToggleID.defaultOrder {
        didSet { persistToggles() }
    }

    private var caffeineProcess: Process?
    private var refreshTimer: Timer?

    func start() {
        loadToggles()
        readStates()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.readStates()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        disableCaffeinate()
    }

    // MARK: - Toggle Persistence

    private func loadToggles() {
        guard let saved = UserDefaults.standard.stringArray(forKey: "quickTogglesOrder") else { return }
        let ids = saved.compactMap { QuickToggleID(rawValue: $0) }
        if !ids.isEmpty { enabledToggles = ids }
    }

    private func persistToggles() {
        UserDefaults.standard.set(enabledToggles.map(\.rawValue), forKey: "quickTogglesOrder")
    }

    func isEnabled(_ id: QuickToggleID) -> Bool {
        enabledToggles.contains(id)
    }

    func setEnabled(_ id: QuickToggleID, enabled: Bool) {
        if enabled {
            if !enabledToggles.contains(id) { enabledToggles.append(id) }
        } else {
            enabledToggles.removeAll { $0 == id }
        }
    }

    func move(from source: IndexSet, to destination: Int) {
        enabledToggles.move(fromOffsets: source, toOffset: destination)
    }

    // MARK: - Unified state/action dispatch

    func isOn(_ id: QuickToggleID) -> Bool {
        switch id {
        case .darkMode:     isDarkMode
        case .caffeinate:   isCaffeinated
        case .nosleep:      isNosleep
        case .wifi:         isWifiOn
        case .bluetooth:    isBluetoothOn
        case .stageManager: isStageManager
        case .hiddenFiles:  isHiddenFiles
        case .lowPower:     isLowPower
        }
    }

    func toggle(_ id: QuickToggleID) {
        switch id {
        case .darkMode:     toggleDarkMode()
        case .caffeinate:   toggleCaffeinate()
        case .nosleep:      toggleNosleep()
        case .wifi:         toggleWifi()
        case .bluetooth:    toggleBluetooth()
        case .stageManager: toggleStageManager()
        case .hiddenFiles:  toggleHiddenFiles()
        case .lowPower:     toggleLowPower()
        }
    }

    // MARK: - Read All States

    private func readStates() {
        isDarkMode = UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"

        // Read states that require shell commands off the main thread
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self else { return }

            let nosleepResult = self.runShellQuiet("pmset -g | grep SleepDisabled")
            let nosleep = nosleepResult.contains("1")

            let wifiResult = self.runShellQuiet("networksetup -getairportpower en0")
            let wifiOn = wifiResult.contains("On")

            let btResult = self.runShellQuiet("defaults read /Library/Preferences/com.apple.Bluetooth ControllerPowerState 2>/dev/null || echo 1")
            let btOn = btResult.trimmingCharacters(in: .whitespacesAndNewlines) != "0"

            let stageResult = self.runShellQuiet("defaults read com.apple.WindowManager GloballyEnabled 2>/dev/null || echo 0")
            let stage = stageResult.trimmingCharacters(in: .whitespacesAndNewlines) == "1"

            let hiddenResult = self.runShellQuiet("defaults read com.apple.finder AppleShowAllFiles 2>/dev/null || echo 0")
            let hidden = hiddenResult.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let showHidden = hidden == "1" || hidden == "true" || hidden == "yes"

            let lowPowerResult = self.runShellQuiet("pmset -g | grep lowpowermode")
            let lowPower = lowPowerResult.contains("1")

            DispatchQueue.main.async {
                self.isNosleep = nosleep
                self.isWifiOn = wifiOn
                self.isBluetoothOn = btOn
                self.isStageManager = stage
                self.isHiddenFiles = showHidden
                self.isLowPower = lowPower
            }
        }
    }

    // MARK: - Dark Mode

    private func toggleDarkMode() {
        runAppleScript("""
            tell application "System Events"
                tell appearance preferences
                    set dark mode to not dark mode
                end tell
            end tell
        """)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.readStates()
        }
    }

    // MARK: - Caffeinate

    private func toggleCaffeinate() {
        if isCaffeinated { disableCaffeinate() } else { enableCaffeinate() }
    }

    private func enableCaffeinate() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        // Tie the assertion to this process so it cannot outlive NotchKit
        // (e.g. after an update or crash) and keep preventing display sleep.
        process.arguments = ["-di", "-w", String(ProcessInfo.processInfo.processIdentifier)]
        do {
            try process.run()
            caffeineProcess = process
            isCaffeinated = true
        } catch {
            Logger.widget.error("Failed to start caffeinate: \(error.localizedDescription)")
        }
    }

    private func disableCaffeinate() {
        caffeineProcess?.terminate()
        caffeineProcess = nil
        isCaffeinated = false
    }

    // MARK: - Nosleep

    private func toggleNosleep() {
        let target = !isNosleep
        isNosleep = target  // Optimistic update
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.runPrivilegedCommand("pmset disablesleep \(target ? 1 : 0)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self?.readStates()
            }
        }
    }

    // MARK: - WiFi

    private func toggleWifi() {
        let newState = isWifiOn ? "off" : "on"
        isWifiOn = !isWifiOn  // Optimistic update
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = self?.runShellQuiet("networksetup -setairportpower en0 \(newState)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self?.readStates()
            }
        }
    }

    // MARK: - Bluetooth

    private func toggleBluetooth() {
        // Use the private but stable IOBluetooth plist + blueutil if available,
        // otherwise fall back to AppleScript to open and toggle in System Settings.
        let newState = isBluetoothOn ? "off" : "on"
        isBluetoothOn = !isBluetoothOn  // Optimistic update
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            // Try blueutil first (brew install blueutil)
            let which = self.runShellQuiet("which blueutil 2>/dev/null").trimmingCharacters(in: .whitespacesAndNewlines)
            if !which.isEmpty {
                _ = self.runShellQuiet("blueutil --power \(newState == "on" ? "1" : "0")")
            } else {
                // Fallback: use the system_profiler approach isn't great for toggling,
                // so open System Settings Bluetooth pane as last resort
                DispatchQueue.main.async {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")!)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self.readStates()
            }
        }
    }

    // MARK: - Stage Manager

    private func toggleStageManager() {
        let newVal = isStageManager ? "false" : "true"
        isStageManager = !isStageManager
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = self?.runShellQuiet("defaults write com.apple.WindowManager GloballyEnabled -bool \(newVal) && killall Dock 2>/dev/null")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self?.readStates()
            }
        }
    }

    // MARK: - Hidden Files

    private func toggleHiddenFiles() {
        let newVal = isHiddenFiles ? "false" : "true"
        isHiddenFiles = !isHiddenFiles
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = self?.runShellQuiet("defaults write com.apple.finder AppleShowAllFiles -bool \(newVal) && killall Finder 2>/dev/null")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self?.readStates()
            }
        }
    }

    // MARK: - Low Power Mode

    private func toggleLowPower() {
        let target = !isLowPower
        isLowPower = target  // Optimistic update
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.runPrivilegedCommand("pmset -a lowpowermode \(target ? 1 : 0)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self?.readStates()
            }
        }
    }

    // MARK: - Helpers

    private func runAppleScript(_ source: String) {
        guard let script = NSAppleScript(source: source) else { return }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
        if let error {
            Logger.widget.error("AppleScript error: \(error)")
        }
    }

    func runShellQuiet(_ command: String, timeout: TimeInterval = 5) -> String {
        let result = Shell.run(command, timeout: timeout)
        return result.output
    }

    private func runPrivilegedCommand(_ command: String) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        task.arguments = ["-n", "/bin/sh", "-c", command]
        task.standardOutput = Pipe()
        task.standardError = Pipe()
        try? task.run()
        task.waitUntilExit()
        if task.terminationStatus != 0 {
            let escaped = command.replacingOccurrences(of: "\\", with: "\\\\")
                                 .replacingOccurrences(of: "\"", with: "\\\"")
            let src = "do shell script \"\(escaped)\" with administrator privileges"
            var error: NSDictionary?
            NSAppleScript(source: src)?.executeAndReturnError(&error)
        }
    }
}
