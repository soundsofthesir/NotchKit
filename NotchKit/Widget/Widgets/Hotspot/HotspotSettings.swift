import SwiftUI

struct HotspotSettings: View {

    @Environment(HotspotManager.self) private var manager
    @State private var ssidDraft: String = ""
    @State private var passwordDraft: String = ""
    @State private var usePasswordDraft: Bool = false
    @State private var showPassword: Bool = false
    @State private var isSaving: Bool = false
    @State private var preferredSSIDs: [String] = []
    @State private var isLoadingSSIDs: Bool = false

    var body: some View {
        Form {
            Section("Hotspot") {
                // Status
                HStack(spacing: 6) {
                    Circle()
                        .fill(manager.isActive ? .green : manager.isInstalled ? .secondary : .red)
                        .frame(width: 6, height: 6)
                    Text(manager.isActive ? "Active" : manager.isInstalled ? "Inactive" : "Not installed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // SSID
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Hotspot SSID")
                            .font(.callout)
                        Spacer()
                        Menu {
                            if isLoadingSSIDs {
                                Text("Loading…")
                            } else if preferredSSIDs.isEmpty {
                                Text("No saved networks")
                            } else {
                                ForEach(preferredSSIDs, id: \.self) { ssid in
                                    Button(ssid) { ssidDraft = ssid }
                                }
                            }
                            Divider()
                            Button {
                                refreshPreferredSSIDs()
                            } label: {
                                Label("Refresh", systemImage: "arrow.clockwise")
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "list.bullet")
                                    .font(.system(size: 10))
                                Text("Saved networks")
                                    .font(.caption)
                            }
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                    TextField("iPhone hotspot name", text: $ssidDraft)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11, design: .monospaced))
                }
            }

            Section("Password") {
                Toggle("Override password", isOn: $usePasswordDraft)

                if usePasswordDraft {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Hotspot Password")
                            .font(.callout)
                        HStack(spacing: 4) {
                            if showPassword {
                                TextField("Password", text: $passwordDraft)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 11, design: .monospaced))
                            } else {
                                SecureField("Password", text: $passwordDraft)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 11, design: .monospaced))
                            }
                            Button {
                                showPassword.toggle()
                            } label: {
                                Image(systemName: showPassword ? "eye.slash" : "eye")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("This password is passed directly to the daemon and stored in the LaunchDaemon plist. It is not encrypted.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                HStack {
                    Spacer()
                    Button {
                        save()
                    } label: {
                        if isSaving {
                            ProgressView()
                                .controlSize(.small)
                                .frame(width: 80)
                        } else {
                            Text(hasChanges ? "Save & Reload" : "Saved")
                                .frame(width: 80)
                        }
                    }
                    .disabled(!hasChanges || isSaving || ssidDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                Text("Saving writes the daemon plist and reloads the service. Requires admin privileges.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear { loadDrafts() }
    }

    // MARK: - Helpers

    private func loadDrafts() {
        ssidDraft = manager.ssid
        passwordDraft = manager.password
        usePasswordDraft = manager.usePassword
        refreshPreferredSSIDs()
    }

    private func refreshPreferredSSIDs() {
        isLoadingSSIDs = true
        DispatchQueue.global(qos: .userInitiated).async {
            let list = manager.preferredSSIDs()
            DispatchQueue.main.async {
                preferredSSIDs = list
                isLoadingSSIDs = false
            }
        }
    }

    private var hasChanges: Bool {
        ssidDraft != manager.ssid
        || passwordDraft != manager.password
        || usePasswordDraft != manager.usePassword
    }

    private func save() {
        isSaving = true
        manager.ssid = ssidDraft
        manager.password = passwordDraft
        manager.usePassword = usePasswordDraft
        manager.saveConfig()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            isSaving = false
        }
    }
}
