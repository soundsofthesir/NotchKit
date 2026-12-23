import SwiftUI

/// Gesture & behavior settings tab: hover, swipe, auto-close, scroll position.
struct GestureSettingsView: View {

    @AppStorage("allowGestures") private var allowGestures = true
    @AppStorage("swipeMediaControl") private var swipeMediaControl = true
    @AppStorage("invertMediaSwipe") private var invertMediaSwipe = false
    @AppStorage("hoverToOpen") private var hoverToOpen = false

    // Hover timing
    @AppStorage("hoverEnterDelay") private var hoverEnterDelay: Double = 0.05
    @AppStorage("hoverExitDelay") private var hoverExitDelay: Double = 0.3

    // Activation zone — spatial hover sensitivity (padding around the notch)
    @AppStorage("activationZonePadding") private var activationZonePadding: Double = 30

    // Auto-close
    @AppStorage("autoCloseEnabled") private var autoCloseEnabled = false
    @AppStorage("autoCloseDelay") private var autoCloseDelay: Double = 10

    // Scroll position
    @AppStorage("rememberScrollPosition") private var rememberScrollPosition = true
    @AppStorage("scrollPositionTimeout") private var scrollPositionTimeout: Double = 0

    // Mouse wheel
    @AppStorage("mouseWheelScrollsHorizontally") private var mouseWheelScrollsHorizontally = true

    var body: some View {
        SettingsForm {
            SettingsSection(title: "Mouse & Hover") {
                SettingsRow { Toggle("Allow gestures on the notch", isOn: $allowGestures) }
                SettingsRow { Toggle("Always open on hover", isOn: $hoverToOpen) }
                SettingsRow { Toggle("Mouse wheel scrolls widgets horizontally", isOn: $mouseWheelScrollsHorizontally) }

                if allowGestures {
                    SettingsRow {
                        Text("Swipe down on the notch to open the nook, or swipe up to close it.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                SettingsRow {
                    SettingsSlider(label: "Enter Delay", value: $hoverEnterDelay, range: 0...0.5, step: 0.01, unit: "ms",
                                   displayValue: "\(Int(hoverEnterDelay * 1000))")
                }
                SettingsRow {
                    SettingsSlider(label: "Exit Delay", value: $hoverExitDelay, range: 0.05...1.0, step: 0.05, unit: "ms",
                                   displayValue: "\(Int(hoverExitDelay * 1000))")
                }

                SettingsRow {
                    SettingsSlider(label: "Activation Zone", value: $activationZonePadding, range: 0...80, step: 2, unit: "px")
                }
                SettingsRow {
                    Text("How far beyond the notch your cursor triggers the nook. Larger is more sensitive; smaller means you must move closer to the notch.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if hoverEnterDelay != 0.05 || hoverExitDelay != 0.3 || activationZonePadding != 30 {
                    SettingsRow {
                        Button("Reset to Default") {
                            hoverEnterDelay = 0.05
                            hoverExitDelay = 0.3
                            activationZonePadding = 30
                        }
                    }
                }
            }

            SettingsSection(title: "Horizontal Swipe") {
                SettingsRow {
                    Toggle("Control media with horizontal swipe", isOn: $swipeMediaControl)
                        .disabled(!allowGestures)
                }
                SettingsRow {
                    Toggle("Invert media swipe direction", isOn: $invertMediaSwipe)
                        .disabled(!allowGestures || !swipeMediaControl)
                }
            }

            SettingsSection(title: "Auto-Close") {
                SettingsRow { Toggle("Auto-close nook after inactivity", isOn: $autoCloseEnabled) }
                if autoCloseEnabled {
                    SettingsRow {
                        SettingsSlider(label: "Timeout", value: $autoCloseDelay, range: 3...60, step: 1, unit: "s")
                    }
                }
            }

            SettingsSection(title: "Scroll Position") {
                SettingsRow { Toggle("Remember scroll position", isOn: $rememberScrollPosition) }

                if rememberScrollPosition {
                    SettingsRow {
                        SettingsSlider(label: "Reset After", value: $scrollPositionTimeout, range: 0...120, step: 5, unit: "s",
                                       displayValue: scrollPositionTimeout == 0 ? "Never" : "\(Int(scrollPositionTimeout))")
                    }
                    SettingsRow {
                        Text(scrollPositionTimeout == 0
                             ? "The scroll position will be remembered until you change it."
                             : "After \(Int(scrollPositionTimeout))s of the nook being closed, scroll resets to the beginning.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
