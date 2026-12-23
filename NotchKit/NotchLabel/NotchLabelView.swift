import SwiftUI

/// The floating value that sits beside (or under) the notch.
///
/// Presentation settings live here as @AppStorage rather than on the manager, so
/// dragging a slider in Settings re-renders the label immediately. The value
/// itself comes from `NotchLabelManager.tokens(for:)`, read inside this body so
/// SwiftUI tracks the underlying @Observable managers.
struct NotchLabelView: View {

    @Environment(NotchLabelManager.self) private var manager

    @AppStorage("notchLabelSource") private var sourceRaw: String = NotchLabelSource.fallback.rawValue
    @AppStorage("notchLabelTemplate") private var template: String = "{free}"
    @AppStorage("notchLabelFontSize") private var fontSize: Double = 13
    @AppStorage("notchLabelColorHex") private var colorHex: String = "#FFFFFF"
    @AppStorage("notchLabelShadowStrength") private var shadowStrength: Double = 1.0
    @AppStorage("notchLabelFontWeight") private var weightRaw: String = NotchLabelWeight.fallback.rawValue
    @AppStorage("notchLabelMonospacedDigits") private var monospacedDigits: Bool = true

    private var source: NotchLabelSource { NotchLabelSource.from(sourceRaw) }
    private var weight: NotchLabelWeight { NotchLabelWeight.from(weightRaw) }

    /// An empty template would render nothing at all, leaving the user staring at
    /// a blank menu bar with no clue why. Fall back to the source's own default
    /// so clearing the field is recoverable rather than a dead end.
    private var effectiveTemplate: String {
        template.trimmingCharacters(in: .whitespaces).isEmpty ? source.defaultTemplate : template
    }

    var body: some View {
        if let tokens = manager.tokens(for: source) {
            let text = NotchLabelFormat.render(template: effectiveTemplate, tokens: tokens)
            if !text.isEmpty {
                NotchLabelText(
                    text: text,
                    fontSize: fontSize,
                    weight: weight,
                    color: .fromHex(colorHex),
                    shadowStrength: shadowStrength,
                    monospacedDigits: monospacedDigits
                )
            }
        }
    }
}

// MARK: - Text

/// The rendered text itself, split out so Settings can preview it without
/// standing up a manager or touching the live source.
struct NotchLabelText: View {

    let text: String
    let fontSize: Double
    let weight: NotchLabelWeight
    let color: Color
    let shadowStrength: Double
    let monospacedDigits: Bool

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .fixedSize(horizontal: true, vertical: false)
            // Two shadows: a tight dark one for edge definition against a busy
            // wallpaper, and a wider soft one so white text still separates from
            // a light background. A single shadow does one or the other, not both.
            .shadow(color: .black.opacity(0.55 * shadowStrength), radius: 1.5 * shadowStrength, y: 0.5)
            .shadow(color: .black.opacity(0.30 * shadowStrength), radius: 5 * shadowStrength, y: 1)
            .allowsHitTesting(false)
            .accessibilityLabel(text)
    }

    private var font: Font {
        let base = Font.system(size: fontSize, weight: weight.fontWeight)
        // Monospaced digits stop the label shifting sideways every time a digit
        // changes width -- very visible on a value pinned beside the notch.
        return monospacedDigits ? base.monospacedDigit() : base
    }
}
