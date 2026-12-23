import SwiftUI

struct RemoteDesktopSettings: View {

    @AppStorage("rdmGroupByFolder") private var groupByFolder = false
    @AppStorage("rdmShowRDP") private var showRDP = true
    @AppStorage("rdmShowVNC") private var showVNC = true
    @AppStorage("rdmShowSSH") private var showSSH = true
    @AppStorage("rdmShowSFTP") private var showSFTP = true
    @AppStorage("rdmRefreshInterval") private var refreshInterval = 5

    var body: some View {
        Form {
            Section("Connection Types") {
                Toggle("RDP", isOn: $showRDP)
                Toggle("VNC", isOn: $showVNC)
                Toggle("SSH", isOn: $showSSH)
                Toggle("SFTP", isOn: $showSFTP)
            }

            Section("Display") {
                Toggle("Group by folder", isOn: $groupByFolder)

                Picker("Refresh interval", selection: $refreshInterval) {
                    Text("3s").tag(3)
                    Text("5s").tag(5)
                    Text("10s").tag(10)
                    Text("30s").tag(30)
                }
            }

            Section {
                Text("Reads connections from Devolutions Remote Desktop Manager. RDM must be installed and have at least one saved connection.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
