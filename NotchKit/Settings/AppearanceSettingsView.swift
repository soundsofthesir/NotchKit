import SwiftUI

/// Appearance settings tab: presets, nook dimensions & style, widget style, display, animation.
struct AppearanceSettingsView: View {

    @AppStorage("nookWidth") private var nookWidth: Double = 600
    @AppStorage("nookHeight") private var nookHeight: Double = 360
    @AppStorage("animationStyle") private var animationStyle: String = "smooth"

    // Nook style
    @AppStorage("nookCornerRadius") private var nookCornerRadius: Double = 20
    @AppStorage("nookOpacity") private var nookOpacity: Double = 1.0
    @AppStorage("nookPadding") private var nookPadding: Double = 10
    @AppStorage("nookShrinkToFit") private var nookShrinkToFit: Bool = true
    @AppStorage("oledMode") private var oledMode: Bool = false
    @AppStorage("shadowEnabled") private var shadowEnabled: Bool = true
    @AppStorage("shadowIntensity") private var shadowIntensity: Double = 1.0

    // Notch fine tuning (inlined from NotchFineTuningView)
    @AppStorage("notchWidthAdjust") private var widthAdjust: Double = 0
    @AppStorage("notchHeightAdjust") private var heightAdjust: Double = 0

    // Display
    @AppStorage("showLiveActivity") private var showLiveActivity = true

    // Widget style
    @AppStorage("widgetCornerRadius") private var widgetCornerRadius: Double = 12
    @AppStorage("widgetSpacing") private var widgetSpacing: Double = 8
    @AppStorage("widgetBackgroundOpacity") private var widgetBackgroundOpacity: Double = 0.06
    @AppStorage("widgetSnapToGrid") private var widgetSnapToGrid: Bool = true

    // On-screen nook preview
    @State private var previewOverlay = NookPreviewOverlay()
    @State private var fadeWorkItem: DispatchWorkItem?

    var body: some View {
        SettingsForm {
            // MARK: - Presets

            SettingsSection(title: "Presets") {
                SettingsRow {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Quick-apply a visual style as a starting point, then tweak individual settings below.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 6) {
                            ForEach(AppearancePreset.allCases) { preset in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        applyPresetLocally(preset)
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

            // MARK: - Animation

            SettingsSection(title: "Animation") {
                SettingsRow {
                    Picker("Style", selection: $animationStyle) {
                        ForEach(AnimationStyle.allCases) { style in
                            Text(style.displayName).tag(style.rawValue)
                        }
                    }
                }
                if let style = AnimationStyle(rawValue: animationStyle) {
                    SettingsRow {
                        Text(style.description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                SettingsRow {
                    Button("Preview") {
                        NotificationCenter.default.post(name: .notchKitOpenNook, object: nil)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            NotificationCenter.default.post(name: .notchKitCloseNook, object: nil)
                        }
                    }
                }
            }

            // MARK: - Nook

            SettingsSection(title: "Nook") {
                SettingsRow {
                    SettingsSlider(label: "Width", value: $nookWidth, range: 500...1200, step: 10, unit: "px",
                                   onEditingChanged: handleEditingChanged)
                }
                SettingsRow {
                    SettingsSlider(label: "Height", value: $nookHeight, range: 200...500, step: 10, unit: "px",
                                   onEditingChanged: handleEditingChanged)
                }
                SettingsRow { Toggle("Shrink to fit widgets", isOn: $nookShrinkToFit) }

                SettingsRow { Toggle("OLED mode", isOn: $oledMode) }
                SettingsRow { SettingsSlider(label: "Corner Radius", value: $nookCornerRadius, range: 4...40, step: 1, unit: "px") }
                if !oledMode {
                    SettingsRow {
                        SettingsSlider(label: "Background Opacity", value: $nookOpacity, range: 0.3...1.0, step: 0.05, unit: "%",
                                       displayValue: "\(Int(nookOpacity * 100))")
                    }
                }
                SettingsRow { SettingsSlider(label: "Padding", value: $nookPadding, range: 0...24, step: 1, unit: "px") }

                SettingsRow { Toggle("Enable shadow", isOn: $shadowEnabled) }
                if shadowEnabled {
                    SettingsRow {
                        SettingsSlider(label: "Intensity", value: $shadowIntensity, range: 0.2...2.0, step: 0.1, unit: "×",
                                       displayValue: String(format: "%.1f", shadowIntensity))
                    }
                }

                SettingsRow {
                    Text("Adjust if the overlay doesn't align perfectly with your hardware notch.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                SettingsRow {
                    SettingsSlider(label: "Width Adjust", value: $widthAdjust, range: -40...40, step: 1, unit: "px",
                                   displayValue: "\(widthAdjust > 0 ? "+" : "")\(Int(widthAdjust))",
                                   onEditingChanged: handleEditingChanged)
                }
                SettingsRow {
                    SettingsSlider(label: "Height Adjust", value: $heightAdjust, range: -10...10, step: 1, unit: "px",
                                   displayValue: "\(heightAdjust > 0 ? "+" : "")\(Int(heightAdjust))",
                                   onEditingChanged: handleEditingChanged)
                }
                if widthAdjust != 0 || heightAdjust != 0 {
                    SettingsRow {
                        Button("Reset Fine Tuning") {
                            widthAdjust = 0
                            heightAdjust = 0
                        }
                    }
                }
            }
            .onChange(of: nookWidth) { _, _ in updatePreviewFrame() }
            .onChange(of: nookHeight) { _, _ in updatePreviewFrame() }

            // MARK: - Widgets

            SettingsSection(title: "Widgets") {
                SettingsRow { Toggle("Snap to grid", isOn: $widgetSnapToGrid) }
                SettingsRow {
                    Text("Hold \u{2318} with the nook open to show resize handles on each widget.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                SettingsRow { SettingsSlider(label: "Corner Radius", value: $widgetCornerRadius, range: 0...24, step: 1, unit: "px") }
                SettingsRow {
                    SettingsSlider(label: "Background Opacity", value: $widgetBackgroundOpacity, range: 0...0.2, step: 0.01, unit: "%",
                                   displayValue: "\(Int(widgetBackgroundOpacity * 100))")
                }
                SettingsRow { SettingsSlider(label: "Spacing", value: $widgetSpacing, range: 0...20, step: 1, unit: "px") }
            }

            // MARK: - Display

            SettingsSection(title: "Display") {
                SettingsRow { Toggle("Show live activity indicators", isOn: $showLiveActivity) }
            }

            // MARK: - Reset

            if !isActivePreset(.default) {
                SettingsSection(title: "") {
                    SettingsRow {
                        Button("Reset Appearance to Default") {
                            applyPresetLocally(.default)
                        }
                    }
                }
            }
        }
        .onDisappear {
            fadeWorkItem?.cancel()
            previewOverlay.hide()
        }
    }

    // MARK: - Preset Helpers

    private var currentValues: AppearanceValues {
        (nookCornerRadius, widgetCornerRadius, widgetSpacing,
         widgetBackgroundOpacity, nookPadding, nookOpacity,
         shadowEnabled, shadowIntensity)
    }

    private func applyPresetLocally(_ preset: AppearancePreset) {
        nookCornerRadius = preset.nookCornerRadius
        widgetCornerRadius = preset.widgetCornerRadius
        widgetSpacing = preset.widgetSpacing
        widgetBackgroundOpacity = preset.widgetBackgroundOpacity
        nookPadding = preset.nookPadding
        nookOpacity = preset.nookOpacity
        shadowEnabled = preset.shadowEnabled
        shadowIntensity = preset.shadowIntensity
    }

    private func isActivePreset(_ preset: AppearancePreset) -> Bool {
        currentValues == preset.values
    }

    // MARK: - Preview

    private func updatePreviewFrame() {
        previewOverlay.show(width: nookWidth, height: nookHeight)
    }

    private func handleEditingChanged(_ editing: Bool) {
        fadeWorkItem?.cancel()
        if editing {
            previewOverlay.show(width: nookWidth, height: nookHeight)
        } else {
            let work = DispatchWorkItem { [previewOverlay] in
                previewOverlay.hide()
            }
            fadeWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
        }
    }
}
