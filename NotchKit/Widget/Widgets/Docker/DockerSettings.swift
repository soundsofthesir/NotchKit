import SwiftUI

struct DockerSettings: View {

    @AppStorage("dockerShowStopped") private var showStopped: Bool = true
    @AppStorage("dockerRefreshInterval") private var refreshInterval: Int = 5

    var body: some View {
        Form {
            Section("Display") {
                Toggle("Show stopped containers", isOn: $showStopped)
                    .help("When disabled, only running containers are shown.")
            }

            Section("Refresh") {
                Stepper("Refresh every \(refreshInterval)s", value: $refreshInterval, in: 2...30, step: 1)
            }
        }
        .formStyle(.grouped)
    }
}
