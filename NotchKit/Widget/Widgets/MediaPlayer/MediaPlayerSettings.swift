import SwiftUI

struct MediaPlayerSettings: View {
    @AppStorage("albumCornerRadius") private var albumCornerRadius: Double = 8
    @AppStorage("hideMediaWhenIdle") private var hideMediaWhenIdle: Bool = true

    var body: some View {
        Form {
            Section("Visibility") {
                Toggle("Hide when no media is playing", isOn: $hideMediaWhenIdle)
            }

            Section("Album Art") {
                HStack {
                    Text("Corner radius")
                    Slider(value: $albumCornerRadius, in: 0...20, step: 1)
                    Text("\(Int(albumCornerRadius))px")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}
