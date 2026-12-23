import SwiftUI

struct SSHSettings: View {

    @AppStorage("sshConfigPath") private var configPath: String = ""
    @AppStorage("sshUseDefaultTerminal") private var useDefault: Bool = true
    @AppStorage("sshTerminalOverride") private var overrideBundleID: String = ""
    @State private var availableTerminals: [TmuxManager.TerminalApp] = []
    @State private var showFilePicker = false

    var body: some View {
        Form {
            Section("SSH Config") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Config File Path")
                        .font(.callout)
                    TextField("~/.ssh/config (default)", text: $configPath)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11, design: .monospaced))
                }

                Text("Leave empty to use the default ~/.ssh/config file.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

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

                    Text("Override the global default terminal for SSH connections only.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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
