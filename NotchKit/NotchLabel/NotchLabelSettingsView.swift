import SwiftUI

/// Settings for the floating value beside the notch.
///
/// A standalone section embedded into the Indicators tab -- the same composition
/// the Hotkey section uses inside General -- so IndicatorSettingsView stays
/// within the file-size guideline.
struct NotchLabelSettingsSection: View {

    @AppStorage("notchLabelEnabled") private var isEnabled: Bool = false
    @AppStorage("notchLabelSource") private var sourceRaw: String = NotchLabelSource.fallback.rawValue
    @AppStorage("notchLabelTemplate") private var template: String = "{free}"
    @AppStorage("notchLabelAnchor") private var anchorRaw: String = NotchLabelAnchor.fallback.rawValue
    @AppStorage("notchLabelOffsetX") private var offsetX: Double = 0
    @AppStorage("notchLabelOffsetY") private var offsetY: Double = 0
    @AppStorage("notchLabelFontSize") private var fontSize: Double = 13
    @AppStorage("notchLabelColorHex") private var colorHex: String = "#FFFFFF"
    @AppStorage("notchLabelShadowStrength") private var shadowStrength: Double = 1.0
    @AppStorage("notchLabelFontWeight") private var weightRaw: String = NotchLabelWeight.fallback.rawValue
    @AppStorage("notchLabelMonospacedDigits") private var monospacedDigits: Bool = true

    @Environment(NotchLabelManager.self) private var manager

    private var source: NotchLabelSource { NotchLabelSource.from(sourceRaw) }
    private var anchor: NotchLabelAnchor { NotchLabelAnchor.from(anchorRaw) }
    private var weight: NotchLabelWeight { NotchLabelWeight.from(weightRaw) }

    private var isDefaultStyling: Bool {
        fontSize == 13 && colorHex == "#FFFFFF" && shadowStrength == 1.0
            && weightRaw == NotchLabelWeight.fallback.rawValue && monospacedDigits
            && offsetX == 0 && offsetY == 0
    }

    var body: some View {
        SettingsSection(
            title: "Notch Label",
            footer: "A value floating beside the notch, always visible while the nook is closed. It is click-through, so it never blocks the menu bar -- but it can sit on top of menu titles or status icons on a crowded bar. Move it with the position picker and the nudge sliders."
        ) {
            SettingsRow { Toggle("Enabled", isOn: $isEnabled) }

            if isEnabled {
                sourceRow
                templateRow
                positionRows
                styleRows
                previewRow

                if !isDefaultStyling {
                    SettingsRow {
                        Button("Restore Default Style") { restoreDefaultStyle() }
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: - Source

    private var sourceRow: some View {
        SettingsRow {
            Picker("Shows", selection: $sourceRaw) {
                ForEach(NotchLabelSource.allCases) { option in
                    Label(option.displayName, systemImage: option.systemImage)
                        .tag(option.rawValue)
                }
            }
            .onChange(of: sourceRaw) { _, newValue in
                // Reset the template when the source changes, so the label can
                // never land on a token the new source cannot resolve and render
                // as a literal "{free}".
                template = NotchLabelSource.from(newValue).defaultTemplate
            }
        }
    }

    // MARK: - Template

    private var templateRow: some View {
        SettingsRow {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Text")
                        .frame(width: 120, alignment: .leading)
                    TextField(source.defaultTemplate, text: $template)
                        .textFieldStyle(.roundedBorder)
                }

                HStack(spacing: 6) {
                    Text("Insert:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ForEach(source.tokens, id: \.self) { token in
                        Button("{\(token)}") { template += "{\(token)}" }
                            .font(.system(size: 10).monospaced())
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                    }
                }
            }
        }
    }

    // MARK: - Position

    @ViewBuilder
    private var positionRows: some View {
        SettingsRow {
            HStack {
                Text("Position")
                    .frame(width: 120, alignment: .leading)
                Picker("", selection: $anchorRaw) {
                    ForEach(NotchLabelAnchor.allCases) { option in
                        Text(option.displayName).tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        SettingsRow {
            SettingsSlider(label: "Nudge Across", value: $offsetX, range: -80...80, step: 1, unit: "pt")
        }
        SettingsRow {
            SettingsSlider(label: "Nudge Down", value: $offsetY, range: -40...80, step: 1, unit: "pt")
        }
    }

    // MARK: - Style

    @ViewBuilder
    private var styleRows: some View {
        SettingsRow {
            SettingsSlider(label: "Size", value: $fontSize, range: 9...28, step: 1, unit: "pt")
        }
        SettingsRow {
            HStack {
                Text("Colour")
                    .frame(width: 120, alignment: .leading)
                ColorPicker("", selection: colorBinding, supportsOpacity: false)
                    .labelsHidden()
                Spacer()
            }
        }
        SettingsRow {
            SettingsSlider(
                label: "Shadow",
                value: $shadowStrength,
                range: 0...2, step: 0.1, unit: "",
                displayValue: shadowStrength == 0 ? "Off" : String(format: "%.1f", shadowStrength)
            )
        }
        SettingsRow {
            HStack {
                Text("Weight")
                    .frame(width: 120, alignment: .leading)
                Picker("", selection: $weightRaw) {
                    ForEach(NotchLabelWeight.allCases) { option in
                        Text(option.displayName).tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        SettingsRow {
            Toggle("Monospaced digits", isOn: $monospacedDigits)
        }
    }

    /// Colour is persisted as a `#RRGGBB` string, not archived data: Export
    /// Settings only serialises String/Bool/Int/Double, so a Data-backed colour
    /// would be dropped silently from an exported file.
    private var colorBinding: Binding<Color> {
        Binding(
            get: { .fromHex(colorHex) },
            set: { colorHex = $0.hexString }
        )
    }

    // MARK: - Preview

    private var previewRow: some View {
        SettingsRow {
            VStack(alignment: .leading, spacing: 6) {
                Text("Preview")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                NotchLabelPreview(
                    text: previewText,
                    anchor: anchor,
                    fontSize: fontSize,
                    weight: weight,
                    color: .fromHex(colorHex),
                    shadowStrength: shadowStrength,
                    monospacedDigits: monospacedDigits,
                    offsetX: offsetX,
                    offsetY: offsetY
                )
            }
        }
    }

    /// Live value where the source has one, and a plausible stand-in where it
    /// does not yet -- so the preview is never an empty box mid-configuration.
    private var previewText: String {
        guard let tokens = manager.tokens(for: source) else {
            return NotchLabelFormat.render(template: effectiveTemplate, tokens: Self.placeholderTokens)
        }
        return NotchLabelFormat.render(template: effectiveTemplate, tokens: tokens)
    }

    /// Mirrors NotchLabelView: an empty field falls back to the source default,
    /// so the preview shows exactly what the real label will render.
    private var effectiveTemplate: String {
        template.trimmingCharacters(in: .whitespaces).isEmpty ? source.defaultTemplate : template
    }

    private static let placeholderTokens = NotchLabelTokens(
        free: "23GB", used: "489GB", total: "512GB", percent: "95%", uptime: "3d 4h"
    )

    // MARK: - Actions

    private func restoreDefaultStyle() {
        fontSize = 13
        colorHex = "#FFFFFF"
        shadowStrength = 1.0
        weightRaw = NotchLabelWeight.fallback.rawValue
        monospacedDigits = true
        offsetX = 0
        offsetY = 0
    }
}

// MARK: - Preview Box

/// A miniature notch with the label parked against it, mirroring the real
/// geometry in `NotchView.notchLabelOverlay()`.
struct NotchLabelPreview: View {

    let text: String
    let anchor: NotchLabelAnchor
    let fontSize: Double
    let weight: NotchLabelWeight
    let color: Color
    let shadowStrength: Double
    let monospacedDigits: Bool
    let offsetX: Double
    let offsetY: Double

    private let notchWidth: CGFloat = 110
    private let notchHeight: CGFloat = 26
    private let sideZone: CGFloat = 110
    private let belowZone: CGFloat = 26
    private let edgeGap: CGFloat = 10

    var body: some View {
        ZStack {
            // Stand-in for the wallpaper behind the menu bar, so the drop shadow
            // has something to separate from.
            LinearGradient(
                colors: [Color(nsColor: .systemIndigo).opacity(0.55), Color(nsColor: .systemTeal).opacity(0.35)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.black)
                .frame(width: notchWidth, height: notchHeight)
                .overlay(alignment: anchor.overlayAlignment) {
                    NotchLabelText(
                        text: text,
                        fontSize: fontSize,
                        weight: weight,
                        color: color,
                        shadowStrength: shadowStrength,
                        monospacedDigits: monospacedDigits
                    )
                    .frame(
                        width: anchor == .belowNotch ? nil : sideZone,
                        height: anchor == .belowNotch ? belowZone : nil,
                        alignment: anchor.contentAlignment
                    )
                    .offset(x: previewOffset.x + offsetX, y: previewOffset.y + offsetY)
                }
        }
        .frame(height: 92)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    /// Same displacement rule as `NotchLabelAnchor.baseOffset`, scaled to the
    /// preview's smaller zones.
    private var previewOffset: CGPoint {
        switch anchor {
        case .leftOfNotch: CGPoint(x: -(sideZone + edgeGap), y: 0)
        case .rightOfNotch: CGPoint(x: sideZone + edgeGap, y: 0)
        case .belowNotch: CGPoint(x: 0, y: belowZone + edgeGap)
        }
    }
}
