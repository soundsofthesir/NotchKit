import SwiftUI

struct NetworkDebugSettings: View {

    @AppStorage("networkPingTarget") private var pingTarget: String = "1.1.1.1"
    @AppStorage("networkRefreshInterval") private var refreshInterval: Int = 10

    var body: some View {
        Form {
            Section("Latency Check") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Ping Target")
                        .font(.callout)
                    TextField("1.1.1.1", text: $pingTarget)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11, design: .monospaced))
                }

                Text("Host or IP to ping for latency measurement. Common choices: 1.1.1.1 (Cloudflare), 8.8.8.8 (Google), or your own server.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Refresh") {
                Stepper("Refresh every \(refreshInterval)s", value: $refreshInterval, in: 5...60, step: 5)
            }
        }
        .formStyle(.grouped)
    }
}
