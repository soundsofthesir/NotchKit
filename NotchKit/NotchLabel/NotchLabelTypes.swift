import SwiftUI

// MARK: - Anchor

/// Where the label parks relative to the notch shape.
enum NotchLabelAnchor: String, CaseIterable, Identifiable {
    case leftOfNotch
    case rightOfNotch
    case belowNotch

    var id: String { rawValue }

    static let fallback = NotchLabelAnchor.rightOfNotch

    /// Tolerant parse for the persisted string. An unrecognised value (hand-edited
    /// defaults, or a case removed in a later version) resolves to the default
    /// instead of leaving the label unrenderable.
    static func from(_ raw: String) -> NotchLabelAnchor {
        NotchLabelAnchor(rawValue: raw) ?? fallback
    }

    var displayName: String {
        switch self {
        case .leftOfNotch: "Left"
        case .rightOfNotch: "Right"
        case .belowNotch: "Below"
        }
    }

    /// Which edge of the notch shape the label's box attaches to.
    ///
    /// The box is then shoved fully clear of the shape by `baseOffset`, so the
    /// label ends up just outside that edge rather than overlapping it.
    var overlayAlignment: Alignment {
        switch self {
        case .leftOfNotch: .leading
        case .rightOfNotch: .trailing
        case .belowNotch: .bottom
        }
    }

    /// Where the label sits inside its own box.
    ///
    /// The opposite edge to `overlayAlignment`, which is what keeps the label
    /// hugging the notch: a left-hand label is trailing-aligned in its box, so it
    /// grows leftwards away from the notch instead of drifting off toward the
    /// screen edge as it gets longer.
    var contentAlignment: Alignment {
        switch self {
        case .leftOfNotch: .trailing
        case .rightOfNotch: .leading
        case .belowNotch: .top
        }
    }

    /// Displacement that moves the label's box off the notch shape, leaving
    /// `NotchLabelLayout.edgeGap` of breathing room.
    var baseOffset: CGPoint {
        switch self {
        case .leftOfNotch:
            CGPoint(x: -(NotchLabelLayout.sideZone + NotchLabelLayout.edgeGap), y: 0)
        case .rightOfNotch:
            CGPoint(x: NotchLabelLayout.sideZone + NotchLabelLayout.edgeGap, y: 0)
        case .belowNotch:
            CGPoint(x: 0, y: NotchLabelLayout.belowZone + NotchLabelLayout.edgeGap)
        }
    }

    /// Fixed width of the label's box, or nil when the box sizes to its content.
    var boxWidth: CGFloat? {
        self == .belowNotch ? nil : NotchLabelLayout.sideZone
    }

    /// Fixed height of the label's box, or nil when the box sizes to its content.
    var boxHeight: CGFloat? {
        self == .belowNotch ? NotchLabelLayout.belowZone : nil
    }
}

// MARK: - Source

/// Which value the label reads.
enum NotchLabelSource: String, CaseIterable, Identifiable {
    case freeStorage
    case memory
    case cpu
    case battery
    case uptime

    var id: String { rawValue }

    static let fallback = NotchLabelSource.freeStorage

    static func from(_ raw: String) -> NotchLabelSource {
        NotchLabelSource(rawValue: raw) ?? fallback
    }

    var displayName: String {
        switch self {
        case .freeStorage: "Free Storage"
        case .memory: "Memory"
        case .cpu: "CPU"
        case .battery: "Battery"
        case .uptime: "Uptime"
        }
    }

    var systemImage: String {
        switch self {
        case .freeStorage: "internaldrive"
        case .memory: "memorychip"
        case .cpu: "cpu"
        case .battery: "battery.100percent"
        case .uptime: "clock.arrow.circlepath"
        }
    }

    /// Tokens this source resolves. Anything else stays verbatim in the output.
    var tokens: [String] {
        switch self {
        case .freeStorage, .memory: ["free", "used", "total", "percent"]
        case .cpu, .battery: ["percent"]
        case .uptime: ["uptime"]
        }
    }

    /// Template applied when the user switches source, so the label never lands
    /// on a token the new source cannot resolve.
    var defaultTemplate: String {
        switch self {
        case .freeStorage, .memory: "{free}"
        case .cpu, .battery: "{percent}"
        case .uptime: "{uptime}"
        }
    }

    /// Whether this source needs SystemStatsManager actively sampling.
    /// CPU is a delta between ticks, and memory comes from the same sampler.
    var needsSystemStats: Bool {
        self == .cpu || self == .memory
    }

    /// How often the label's own timer should re-read. Only the point-read
    /// sources need it -- CPU, memory and battery arrive through @Observable
    /// managers that already tick on their own.
    var refreshInterval: TimeInterval? {
        switch self {
        case .freeStorage: 60
        case .uptime: 60
        case .memory, .cpu, .battery: nil
        }
    }
}

// MARK: - Weight

/// Font weights offered for the label.
enum NotchLabelWeight: String, CaseIterable, Identifiable {
    case regular
    case medium
    case semibold
    case bold

    var id: String { rawValue }

    static let fallback = NotchLabelWeight.semibold

    static func from(_ raw: String) -> NotchLabelWeight {
        NotchLabelWeight(rawValue: raw) ?? fallback
    }

    var displayName: String {
        switch self {
        case .regular: "Regular"
        case .medium: "Medium"
        case .semibold: "Semibold"
        case .bold: "Bold"
        }
    }

    var fontWeight: Font.Weight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        }
    }
}

// MARK: - Tokens

/// Pre-formatted values a source resolves for the current tick.
/// A nil field means "this source does not provide this token", which leaves
/// the token verbatim in the rendered string.
struct NotchLabelTokens: Equatable {
    var free: String?
    var used: String?
    var total: String?
    var percent: String?
    var uptime: String?

    static let none = NotchLabelTokens()

    /// Name -> value for the tokens actually resolved this tick.
    var resolved: [String: String] {
        var out: [String: String] = [:]
        if let free { out["free"] = free }
        if let used { out["used"] = used }
        if let total { out["total"] = total }
        if let percent { out["percent"] = percent }
        if let uptime { out["uptime"] = uptime }
        return out
    }
}

// MARK: - Formatting

/// Pure formatting helpers. No state, no I/O -- the unit-testable core of the label.
enum NotchLabelFormat {

    /// Substitutes `{token}` occurrences with their resolved values.
    ///
    /// Unrecognised tokens are left exactly as typed rather than blanked. A
    /// template referring to `{fre}` or to `{free}` under a CPU source then reads
    /// visibly wrong in the label instead of silently vanishing, which is the
    /// only feedback the user gets for a typo in a free-text field.
    static func render(template: String, tokens: NotchLabelTokens) -> String {
        tokens.resolved.reduce(template) { output, entry in
            output.replacingOccurrences(of: "{\(entry.key)}", with: entry.value)
        }
    }

    /// Compact byte count with no space between number and unit: `23GB`, `1.4TB`,
    /// `512MB`. One decimal below 10 units, none at or above, so the label's width
    /// stays roughly stable as the value drifts.
    ///
    /// Decimal (1000-based) units, matching Finder and About This Mac. Using
    /// 1024-based units here would report ~7% lower than the figure the user can
    /// cross-check in Finder.
    static func bytes(_ count: Int64) -> String {
        let value = max(0, count)
        guard value >= 1000 else { return "\(value)B" }

        let units = ["KB", "MB", "GB", "TB", "PB"]
        var scaled = Double(value)
        var unitIndex = -1

        while scaled >= 1000 && unitIndex < units.count - 1 {
            scaled /= 1000
            unitIndex += 1
        }

        let unit = units[unitIndex]
        return scaled >= 10
            ? "\(Int(scaled.rounded()))\(unit)"
            : String(format: "%.1f%@", scaled, unit)
    }

    /// `0.0...1.0` fraction as a whole-number percentage: `95%`.
    static func percent(fraction: Double) -> String {
        guard fraction.isFinite else { return "0%" }
        let clamped = min(max(fraction, 0), 1)
        return "\(Int((clamped * 100).rounded()))%"
    }

    /// Coarse uptime: `3d 4h`, `4h 12m`, `12m`, `<1m`.
    static func uptime(seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0m" }
        let total = Int(seconds)
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60

        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(minutes)m" }
        if minutes > 0 { return "\(minutes)m" }
        return "<1m"
    }
}

// MARK: - Layout

/// Geometry for parking the label around the notch shape.
enum NotchLabelLayout {

    /// Horizontal room reserved either side of the notch for a left/right label.
    /// The overlay frame is the notch width plus twice this, so the label is
    /// pushed clear of the shape by its alignment.
    static let sideZone: CGFloat = 150

    /// Vertical room reserved under the notch for a `belowNotch` label.
    static let belowZone: CGFloat = 40

    /// Gap between the notch edge and the label, so it never kisses the shape.
    static let edgeGap: CGFloat = 10
}
