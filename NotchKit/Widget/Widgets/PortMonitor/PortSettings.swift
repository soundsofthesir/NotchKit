import SwiftUI

struct PortSettings: View {

    @AppStorage("portMinDisplay") private var minPort: Int = 0
    @AppStorage("portRefreshInterval") private var refreshInterval: Int = 3

    var body: some View {
        Form {
            Section("Filter") {
                Stepper("Minimum port: \(minPort)", value: $minPort, in: 0...10000, step: 100)
                    .help("Hide ports below this number. Set to 1024 to hide system/privileged ports.")

                if minPort > 0 {
                    Text("Ports below \(minPort) are hidden.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Refresh") {
                Stepper("Refresh every \(refreshInterval)s", value: $refreshInterval, in: 1...15, step: 1)
            }
        }
        .formStyle(.grouped)
    }
}
