import SwiftUI

/// Settings tab for notch indicator animations — the visual effects
/// that appear around the notch when it's closed.
struct IndicatorSettingsView: View {

    // MARK: - Internet Offline Ripple
    @AppStorage("internetRippleEnabled") private var internetEnabled = true
    @AppStorage("internetRippleRingCount") private var internetRingCount = 3
    @AppStorage("internetRippleCycleDuration") private var internetCycle: Double = 4.0
    @AppStorage("internetRippleMaxExpansion") private var internetExpansion: Double = 25

    // MARK: - Nosleep Ripple
    @AppStorage("nosleepRippleEnabled") private var nosleepEnabled = true
    @AppStorage("nosleepRippleInterval") private var nosleepInterval = 1
    @AppStorage("nosleepRippleRingCount") private var nosleepRingCount = 2
    @AppStorage("nosleepRippleBurstDuration") private var nosleepBurstDuration: Double = 5.0
    @AppStorage("nosleepRippleMaxExpansion") private var nosleepExpansion: Double = 45

    // MARK: - Nosleep Lid Close
    @AppStorage(LidDisplayController.enabledKey) private var nosleepTurnsDisplayOff = true

    // MARK: - Charging Indicator
    @AppStorage("chargingIndicatorEnabled") private var chargingEnabled = true
    @AppStorage("chargingPulseInterval") private var chargingPulseInterval: Double = 3.0
    @AppStorage("chargingPulseSweepSpeed") private var chargingPulseSweepSpeed: Double = 1.5

    // MARK: - Claude Usage Line
    @AppStorage("claudeUsageIndicatorEnabled") private var claudeUsageEnabled = true
    @AppStorage("claudeUsageRedThreshold") private var claudeRedThreshold: Double = 85
    @AppStorage("notchLinePriority") private var notchLinePriority = "battery"
    @AppStorage("claudeUsageCriticalOverride") private var claudeCriticalOverride = true

    // MARK: - Previews
    @State private var previewInternet = false
    @State private var previewNosleep = false
    @State private var previewCharging = false
    @State private var previewClaudeUsage = false

    /// Preview dimensions (a compact version of the notch shape).
    private let previewWidth: CGFloat = 140
    private let previewHeight: CGFloat = 28
    private let previewRadius: CGFloat = 12

    private var currentValues: IndicatorValues {
        (internetRingCount, internetCycle, internetExpansion,
         nosleepInterval, nosleepRingCount, nosleepBurstDuration, nosleepExpansion,
         chargingPulseInterval, chargingPulseSweepSpeed)
    }

    private func applyPreset(_ preset: IndicatorPreset) {
        internetRingCount = preset.internetRingCount
        internetCycle = preset.internetCycle
        internetExpansion = preset.internetExpansion
        nosleepInterval = preset.nosleepInterval
        nosleepRingCount = preset.nosleepRingCount
        nosleepBurstDuration = preset.nosleepBurstDuration
        nosleepExpansion = preset.nosleepExpansion
        chargingPulseInterval = preset.chargingPulseInterval
        chargingPulseSweepSpeed = preset.chargingSweepSpeed
    }

    private func isActivePreset(_ preset: IndicatorPreset) -> Bool {
        currentValues == preset.values
    }

    var body: some View {
        SettingsForm {
            SettingsSection(title: "Presets") {
                SettingsRow {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Indicators are visual effects around the notch that show system state when the nook is closed.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 6) {
                            ForEach(IndicatorPreset.allCases) { preset in
                                Button {
                                    withAnimation(DesignTokens.springFast) {
                                        applyPreset(preset)
                                    }
                                } label: {
                                    Text(preset.displayName)
                                        .font(.system(size: 11, weight: .medium))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .fill(Color.accentColor.opacity(isActivePreset(preset) ? 0.2 : 0.05))
                                                .strokeBorder(Color.accentColor.opacity(isActivePreset(preset) ? 0.5 : 0), lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            // ── Internet Offline ──
            SettingsSection(title: "Internet Offline",
                            footer: "Red ripple rings expand outward from the notch when network connectivity is lost.") {
                SettingsRow { Toggle("Enabled", isOn: $internetEnabled) }

                if internetEnabled {
                    SettingsRow {
                        SettingsSlider(
                            label: "Ring Count",
                            value: Binding(get: { Double(internetRingCount) }, set: { internetRingCount = Int($0) }),
                            range: 1...5, step: 1, unit: "",
                            displayValue: "\(internetRingCount)"
                        )
                    }
                    SettingsRow { SettingsSlider(label: "Cycle Speed", value: $internetCycle, range: 2...10, step: 0.5, unit: "s") }
                    SettingsRow { SettingsSlider(label: "Expansion", value: $internetExpansion, range: 10...80, step: 5, unit: "pt") }
                    SettingsRow {
                        previewBox(isActive: $previewInternet) {
                            InternetRippleView(notchWidth: previewWidth, notchHeight: previewHeight, cornerRadius: previewRadius)
                        }
                    }
                    if internetRingCount != 3 || internetCycle != 4.0 || internetExpansion != 25 {
                        SettingsRow {
                            Button("Restore Default") {
                                internetRingCount = 3; internetCycle = 4.0; internetExpansion = 25
                            }
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            // ── Nosleep Active ──
            SettingsSection(title: "Nosleep Active",
                            footer: "Blue ripple rings burst periodically so you remember the Mac won't sleep when the lid is closed.") {
                SettingsRow { Toggle("Enabled", isOn: $nosleepEnabled) }

                if nosleepEnabled {
                    SettingsRow { Stepper("Burst every \(nosleepInterval) min", value: $nosleepInterval, in: 1...30, step: 1) }
                    SettingsRow {
                        SettingsSlider(
                            label: "Ring Count",
                            value: Binding(get: { Double(nosleepRingCount) }, set: { nosleepRingCount = Int($0) }),
                            range: 1...5, step: 1, unit: "",
                            displayValue: "\(nosleepRingCount)"
                        )
                    }
                    SettingsRow { SettingsSlider(label: "Burst Duration", value: $nosleepBurstDuration, range: 2...10, step: 0.5, unit: "s") }
                    SettingsRow { SettingsSlider(label: "Expansion", value: $nosleepExpansion, range: 10...80, step: 5, unit: "pt") }
                    SettingsRow {
                        previewBox(isActive: $previewNosleep) {
                            NoSleepRippleView(notchWidth: previewWidth, notchHeight: previewHeight, cornerRadius: previewRadius, previewMode: true)
                        }
                    }
                    if nosleepInterval != 1 || nosleepRingCount != 2 || nosleepBurstDuration != 5.0 || nosleepExpansion != 45 {
                        SettingsRow {
                            Button("Restore Default") {
                                nosleepInterval = 1; nosleepRingCount = 2; nosleepBurstDuration = 5.0; nosleepExpansion = 45
                            }
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            // ── Nosleep Lid Close ──
            SettingsSection(title: "Nosleep Lid Close") {
                SettingsRow { Toggle("Turn display off", isOn: $nosleepTurnsDisplayOff) }
            }

            // ── Charging ──
            SettingsSection(title: "Charging",
                            footer: "A green line wraps around the notch proportional to battery level. A bright pulse sweeps along it while charging.") {
                SettingsRow { Toggle("Enabled", isOn: $chargingEnabled) }

                if chargingEnabled {
                    SettingsRow { SettingsSlider(label: "Pulse Interval", value: $chargingPulseInterval, range: 3...30, step: 1, unit: "s") }
                    SettingsRow { SettingsSlider(label: "Sweep Speed", value: $chargingPulseSweepSpeed, range: 0.5...4.0, step: 0.25, unit: "s") }
                    SettingsRow {
                        previewBox(isActive: $previewCharging) {
                            ChargingIndicatorView(notchWidth: previewWidth, notchHeight: previewHeight, cornerRadius: previewRadius, batteryLevel: 0.65)
                        }
                    }
                    if chargingPulseInterval != 3.0 || chargingPulseSweepSpeed != 1.5 {
                        SettingsRow {
                            Button("Restore Default") {
                                chargingPulseInterval = 3.0; chargingPulseSweepSpeed = 1.5
                            }
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            // ── Claude Code Usage ──
            SettingsSection(title: "Claude Code Usage",
                            footer: "An orange line wraps the notch showing your real Claude Code rate-limit usage — the same figure its statusline shows — full at 0% usage, red past the threshold. Requires the statusline hook to be active (see Widgets → Claude Usage).") {
                SettingsRow { Toggle("Enabled", isOn: $claudeUsageEnabled) }

                if claudeUsageEnabled {
                    SettingsRow { SettingsSlider(label: "Red Threshold", value: $claudeRedThreshold, range: 50...100, step: 5, unit: "%") }
                    SettingsRow {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("If charging at the same time, show")
                                .font(.system(size: 11))
                            Picker("", selection: $notchLinePriority) {
                                Text("Battery line").tag("battery")
                                Text("Claude usage line").tag("claude")
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                        }
                    }
                    SettingsRow { Toggle("Critical usage overrides the battery line", isOn: $claudeCriticalOverride) }
                    SettingsRow {
                        previewBox(isActive: $previewClaudeUsage) {
                            ClaudeUsageIndicatorView(
                                notchWidth: previewWidth, notchHeight: previewHeight,
                                cornerRadius: previewRadius,
                                usageFraction: 0.55, redThreshold: 0.85
                            )
                        }
                    }
                }
            }

            // ── Notch Label ──
            // Own file: this section carries its own preview and a dozen controls,
            // which would push this view past the file-size guideline.
            NotchLabelSettingsSection()
        }
    }

    // MARK: - Preview Box

    @ViewBuilder
    private func previewBox<V: View>(isActive: Binding<Bool>, @ViewBuilder content: @escaping () -> V) -> some View {
        VStack(spacing: 6) {
            Button {
                isActive.wrappedValue.toggle()
            } label: {
                Label(isActive.wrappedValue ? "Stop Preview" : "Preview", systemImage: isActive.wrappedValue ? "stop.fill" : "play.fill")
                    .font(.system(size: 11))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            if isActive.wrappedValue {
                ZStack {
                    // Dark background simulating the notch area
                    RoundedRectangle(cornerRadius: previewRadius, style: .continuous)
                        .fill(.black)
                        .frame(width: previewWidth, height: previewHeight)

                    content()
                        .frame(width: previewWidth + 100, height: previewHeight + 60)
                }
                .frame(height: previewHeight + 60)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(.black.opacity(0.3))
                )
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }
}
