import AppKit
import SwiftUI

/// Hex-string <-> Color conversion for persisted colors.
///
/// Settings store colors as `#RRGGBB` strings rather than archived NSColor data:
/// `exportSettings()` filters the defaults domain to String/Bool/Int/Double, so a
/// Data-backed color would be silently dropped from exported settings. The
/// `#RRGGBB` form also matches the convention ColorPickerManager already uses.
extension Color {

    /// Parses `#RRGGBB` or `RRGGBB`, case-insensitive. Returns nil for anything else.
    init?(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let rgb = UInt32(value, radix: 16) else { return nil }
        self.init(
            .sRGB,
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255,
            opacity: 1
        )
    }

    /// Parses `hex`, falling back to `fallback` when the string is malformed.
    /// Used at the settings boundary so a hand-edited defaults value can never
    /// blank the UI element it colors.
    static func fromHex(_ hex: String, fallback: Color = .white) -> Color {
        Color(hex: hex) ?? fallback
    }

    /// `#RRGGBB` for this color, converted through sRGB.
    ///
    /// Components are clamped: a Color from a wide-gamut picker can carry values
    /// outside 0...1, which would otherwise overflow the UInt8 conversion.
    var hexString: String {
        guard let srgb = NSColor(self).usingColorSpace(.sRGB) else { return "#FFFFFF" }
        let channel: (CGFloat) -> Int = { component in
            Int((min(max(component, 0), 1) * 255).rounded())
        }
        return String(
            format: "#%02X%02X%02X",
            channel(srgb.redComponent),
            channel(srgb.greenComponent),
            channel(srgb.blueComponent)
        )
    }
}
