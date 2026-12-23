import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers
import os

/// General settings tab: setup, about.
struct GeneralSettingsView: View {

    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var showResetConfirmation = false

    @AppStorage("enableOnNonNotchScreens") private var enableOnNonNotch = false
    @AppStorage("showInFullscreen") private var showInFullscreen = false
    @AppStorage("preferredDisplayID") private var preferredDisplayID: Int = 0
    @AppStorage("mirrorToAllDisplays") private var mirrorToAllDisplays = false
    @AppStorage("defaultTerminalBundleID") private var defaultTerminal: String = "com.apple.Terminal"
    @State private var availableTerminals: [TmuxManager.TerminalApp] = []
    @State private var availableScreens: [NSScreen] = []
    @State private var showFilePicker = false

    var body: some View {
        SettingsForm {
            SettingsSection(title: "Setup") {
                SettingsRow {
                    Toggle("Launch at login", isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, newValue in
                            setLaunchAtLogin(newValue)
                        }
                }
                SettingsRow {
                    Toggle("Enable on non-notch screens", isOn: $enableOnNonNotch)
                }
                SettingsRow {
                    Toggle("Show in fullscreen apps", isOn: $showInFullscreen)
                }
                HotkeySettingsSection()
            }

            if availableScreens.count > 1 {
                SettingsSection(title: "Display",
                                footer: mirrorToAllDisplays
                                    ? "The nook appears on all connected displays with synchronized state."
                                    : "Choose which screen shows the nook. Screens without a notch use a simulated notch shape.") {
                    SettingsRow {
                        Toggle("Mirror to all displays", isOn: $mirrorToAllDisplays)
                    }
                    if !mirrorToAllDisplays {
                        SettingsRow {
                            Picker("Screen", selection: $preferredDisplayID) {
                                Text("Auto (Built-in)").tag(0)
                                ForEach(availableScreens, id: \.displayID) { screen in
                                    HStack {
                                        Text(screen.displayName)
                                        if screen.hasNotch {
                                            Text("(notch)")
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .tag(Int(screen.displayID))
                                }
                            }
                        }
                    }
                }
            }

            SettingsSection(title: "Default Terminal App",
                            footer: "Used by Tmux, SSH, and other widgets that open a terminal. Individual widgets can override this in their own settings.") {
                SettingsRow {
                    Picker("Terminal", selection: $defaultTerminal) {
                        ForEach(availableTerminals) { terminal in
                            Text(terminal.name).tag(terminal.bundleIdentifier)
                        }
                        if !availableTerminals.contains(where: { $0.bundleIdentifier == defaultTerminal }) {
                            Text(defaultTerminal).tag(defaultTerminal)
                        }
                    }
                }
                SettingsRow {
                    Button("Choose Other App\u{2026}") {
                        showFilePicker = true
                    }
                    .font(.system(size: 11))
                }
            }

            SettingsSection(title: "About") {
                SettingsRow {
                    LabeledContent("Version", value: appVersion)
                }
                SettingsRow {
                    LabeledContent("Build", value: appBuild)
                }
                SettingsRow {
                    HStack(spacing: 12) {
                        Button("Export Settings") { exportSettings() }
                            .font(.system(size: 11))
                        Button("Import Settings") { importSettings() }
                            .font(.system(size: 11))
                    }
                }
                SettingsRow {
                    Button("Reset All Settings", role: .destructive) {
                        showResetConfirmation = true
                    }
                }
            }
        }
        .onAppear { refreshTerminals(); migrateTerminalSetting(); availableScreens = NSScreen.screens }
        .fileImporter(isPresented: $showFilePicker, allowedContentTypes: [.application], allowsMultipleSelection: false) { result in
            handleFilePicker(result)
        }
        .alert("Reset All Settings?", isPresented: $showResetConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                resetSettings()
            }
        } message: {
            Text("This will restore all settings to their defaults. This action cannot be undone.")
        }
    }

    // MARK: - App Info

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private var appBuild: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    // MARK: - Launch at Login

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            Logger.app.error("Failed to set launch at login: \(error.localizedDescription)")
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    // MARK: - Settings Export / Import

    private func exportSettings() {
        let domain = Bundle.main.bundleIdentifier ?? "com.notchkit.app"
        guard let dict = UserDefaults.standard.persistentDomain(forName: domain) else { return }

        // Filter to only serializable values
        let safe = dict.filter { _, v in JSONSerialization.isValidJSONObject([v]) || v is String || v is Bool || v is Int || v is Double }

        guard let data = try? JSONSerialization.data(withJSONObject: safe, options: [.prettyPrinted, .sortedKeys]) else { return }

        let panel = NSSavePanel()
        panel.nameFieldStringValue = "NotchKit-Settings.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? data.write(to: url)
    }

    private func importSettings() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.urls.first,
              let data = try? Data(contentsOf: url),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }

        for (key, value) in dict {
            UserDefaults.standard.set(value, forKey: key)
        }
        UserDefaults.standard.synchronize()
        Logger.app.info("Settings imported from \(url.lastPathComponent)")
    }

    private func resetSettings() {
        let domain = Bundle.main.bundleIdentifier ?? "com.notchkit.app"
        UserDefaults.standard.removePersistentDomain(forName: domain)
        UserDefaults.standard.synchronize()
        Logger.app.info("All settings reset")
    }

    // MARK: - Terminal Discovery

    private func refreshTerminals() {
        let manager = TmuxManager()
        manager.discoverTerminals()
        availableTerminals = manager.availableTerminals
    }

    /// Migrate the old tmux-specific key to the new global key on first run.
    private func migrateTerminalSetting() {
        if UserDefaults.standard.string(forKey: "defaultTerminalBundleID") == nil,
           let old = UserDefaults.standard.string(forKey: "tmuxTerminalBundleID") {
            defaultTerminal = old
        }
    }

    private func handleFilePicker(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first,
              let bundle = Bundle(url: url),
              let bundleID = bundle.bundleIdentifier else { return }
        let appName = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? url.deletingPathExtension().lastPathComponent
        let terminal = TmuxManager.TerminalApp(name: appName, bundleIdentifier: bundleID, url: url)
        if !availableTerminals.contains(where: { $0.bundleIdentifier == bundleID }) {
            availableTerminals.append(terminal)
        }
        defaultTerminal = bundleID
    }
}

// MARK: - Hotkey Settings (Isolated Observation Scope)

/// Extracted so that HotkeyManager observation doesn't invalidate the entire GeneralSettingsView Form.
private struct HotkeySettingsSection: View {

    @Environment(HotkeyManager.self) private var hotkeyManager

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { hotkeyManager.enabled },
            set: { hotkeyManager.enabled = $0 }
        )
    }

    var body: some View {
        SettingsRow {
            Toggle("Global hotkey", isOn: enabledBinding)
        }

        if hotkeyManager.enabled {
            SettingsRow {
                HotkeyRecorderView()
            }

            if !hotkeyManager.hasAccessibility {
                SettingsRow {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                            .font(.system(size: 11))
                        Text("Accessibility permission required for global shortcuts.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Grant Access") {
                            hotkeyManager.requestAccessibility()
                        }
                        .font(.system(size: 11))
                        .controlSize(.small)
                    }
                }
            }
        }
    }
}
