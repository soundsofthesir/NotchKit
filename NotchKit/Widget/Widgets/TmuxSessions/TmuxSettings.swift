import SwiftUI

struct TmuxSettings: View {

    @AppStorage("tmuxUseDefaultTerminal") private var useDefault: Bool = true
    @AppStorage("tmuxTerminalOverride") private var overrideBundleID: String = ""
    @AppStorage("tmuxPersistSessions") private var persistSessions: Bool = true
    @AppStorage("tmuxRestorePrograms") private var restorePrograms: Bool = false
    @State private var availableTerminals: [TmuxManager.TerminalApp] = []
    @State private var showFilePicker = false

    var body: some View {
        Form {
            Section("Terminal App") {
                Toggle("Use app default terminal", isOn: $useDefault)

                if !useDefault {
                    Picker("Terminal", selection: $overrideBundleID) {
                        ForEach(availableTerminals) { terminal in
                            Text(terminal.name).tag(terminal.bundleIdentifier)
                        }
                        if !overrideBundleID.isEmpty && !availableTerminals.contains(where: { $0.bundleIdentifier == overrideBundleID }) {
                            Text(overrideBundleID).tag(overrideBundleID)
                        }
                    }

                    Button("Choose Other App\u{2026}") {
                        showFilePicker = true
                    }
                    .font(.system(size: 11))

                    Text("Override the global default terminal for tmux sessions only.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Session Persistence") {
                Toggle("Save sessions for restore after reboot", isOn: $persistSessions)
                    .font(.system(size: 11))

                if persistSessions {
                    Text("Window layouts, pane splits, and working directories are saved continuously. After a reboot you can restore the full topology.")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)

                    Toggle("Restore running programs", isOn: $restorePrograms)
                        .font(.system(size: 11))

                    if restorePrograms {
                        Text("Re-launches safe programs (vim, htop, ssh, etc.) that were running in each pane. Shell-only panes just cd to the saved directory.")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { refreshTerminals() }
        .fileImporter(isPresented: $showFilePicker, allowedContentTypes: [.application], allowsMultipleSelection: false) { result in
            handleFilePicker(result)
        }
    }

    private func refreshTerminals() {
        let manager = TmuxManager()
        manager.discoverTerminals()
        availableTerminals = manager.availableTerminals
        // Default the override to the first available if empty
        if overrideBundleID.isEmpty, let first = availableTerminals.first {
            overrideBundleID = first.bundleIdentifier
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
        overrideBundleID = bundleID
    }
}
