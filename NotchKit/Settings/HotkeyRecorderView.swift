import SwiftUI

/// A compact shortcut recorder. Click to enter recording mode,
/// then press the desired key combination to set the hotkey.
struct HotkeyRecorderView: View {

    @Environment(HotkeyManager.self) private var hotkeyManager
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 12) {
            Text("Shortcut")
                .frame(width: 120, alignment: .leading)

            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                HStack(spacing: 4) {
                    if isRecording {
                        Text("Press shortcut\u{2026}")
                            .foregroundStyle(.white.opacity(0.5))
                    } else {
                        Text(hotkeyManager.displayString)
                            .foregroundStyle(.primary)
                    }
                }
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .frame(minWidth: 80)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isRecording
                              ? Color.accentColor.opacity(0.15)
                              : Color(nsColor: .controlBackgroundColor))
                        .strokeBorder(isRecording
                                      ? Color.accentColor.opacity(0.5)
                                      : Color(nsColor: .separatorColor),
                                      lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            if isRecording {
                Button("Cancel") {
                    stopRecording()
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
        }
        .onDisappear { stopRecording() }
    }

    // MARK: - Recording

    private func startRecording() {
        isRecording = true
        // Use a local monitor to capture the next key press
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [self] event in
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])

            // Escape cancels recording
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }

            // Require at least one modifier
            guard !mods.isEmpty else { return nil }

            hotkeyManager.keyCode = event.keyCode
            hotkeyManager.modifiers = mods
            stopRecording()
            return nil // consume the event
        }
    }

    private func stopRecording() {
        isRecording = false
        if let m = monitor {
            NSEvent.removeMonitor(m)
            monitor = nil
        }
    }
}
