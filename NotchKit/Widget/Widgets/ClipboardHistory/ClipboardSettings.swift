import SwiftUI

struct ClipboardSettings: View {
    @AppStorage("clipboardMaxItems") private var maxItems: Int = 50
    @AppStorage("clipboardTrackImages") private var trackImages: Bool = true

    var body: some View {
        Form {
            Section("History") {
                Stepper("Max items: \(maxItems)", value: $maxItems, in: 10...200, step: 10)
                Toggle("Track copied images", isOn: $trackImages)
            }
        }
        .formStyle(.grouped)
    }
}
