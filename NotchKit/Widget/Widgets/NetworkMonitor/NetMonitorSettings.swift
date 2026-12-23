import SwiftUI

struct NetMonitorSettings: View {

    @AppStorage("netMonitorInterval") private var interval = 2

    var body: some View {
        Form {
            Section("Refresh") {
                Picker("Interval", selection: $interval) {
                    Text("1s").tag(1)
                    Text("2s").tag(2)
                    Text("5s").tag(5)
                }
            }

            Section {
                Text("Monitors network bandwidth across all active interfaces using macOS netstat. No elevated privileges required.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
