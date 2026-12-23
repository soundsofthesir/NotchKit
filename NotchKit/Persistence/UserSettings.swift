import SwiftUI

/// Central definition of all @AppStorage keys.
enum UserSettings {

    // MARK: - General

    @AppStorage("launchAtLogin") static var launchAtLogin: Bool = false
    @AppStorage("enableOnNonNotchScreens") static var enableOnNonNotchScreens: Bool = false
    @AppStorage("showInFullscreen") static var showInFullscreen: Bool = false

    // MARK: - Nook

    @AppStorage("nookWidth") static var nookWidth: Double = 600
    @AppStorage("nookHeight") static var nookHeight: Double = 360

    // MARK: - Appearance

    @AppStorage("nookCornerRadius") static var nookCornerRadius: Double = 20
    @AppStorage("nookOpacity") static var nookOpacity: Double = 1.0
    @AppStorage("widgetCornerRadius") static var widgetCornerRadius: Double = 12
    @AppStorage("widgetSpacing") static var widgetSpacing: Double = 8
    @AppStorage("widgetBackgroundOpacity") static var widgetBackgroundOpacity: Double = 0.06
    @AppStorage("nookPadding") static var nookPadding: Double = 10
    @AppStorage("nookShrinkToFit") static var nookShrinkToFit: Bool = true
    @AppStorage("widgetSnapToGrid") static var widgetSnapToGrid: Bool = true
    @AppStorage("shadowEnabled") static var shadowEnabled: Bool = true
    @AppStorage("shadowIntensity") static var shadowIntensity: Double = 1.0
    @AppStorage("oledMode") static var oledMode: Bool = false

    // MARK: - Widgets

    @AppStorage("enabledWidgets") static var enabledWidgetsRaw: String = ""

    static var enabledWidgets: [String] {
        get {
            enabledWidgetsRaw.isEmpty ? [] : enabledWidgetsRaw.components(separatedBy: ",")
        }
        set {
            enabledWidgetsRaw = newValue.joined(separator: ",")
        }
    }

    // MARK: - Gestures

    @AppStorage("allowGestures") static var allowGestures: Bool = true
    @AppStorage("swipeMediaControl") static var swipeMediaControl: Bool = true
    @AppStorage("invertMediaSwipe") static var invertMediaSwipe: Bool = false
    @AppStorage("hoverToOpen") static var hoverToOpen: Bool = false

    // MARK: - Hover Timing

    @AppStorage("hoverEnterDelay") static var hoverEnterDelay: Double = 0.05
    @AppStorage("hoverExitDelay") static var hoverExitDelay: Double = 0.3

    // MARK: - Auto-Close

    @AppStorage("autoCloseEnabled") static var autoCloseEnabled: Bool = false
    @AppStorage("autoCloseDelay") static var autoCloseDelay: Double = 10

    // MARK: - Live Activity

    @AppStorage("showLiveActivity") static var showLiveActivity: Bool = true

    // MARK: - Media

    @AppStorage("albumCornerRadius") static var albumCornerRadius: Double = 8
    @AppStorage("hideMediaWhenIdle") static var hideMediaWhenIdle: Bool = true

    // MARK: - Clipboard

    @AppStorage("clipboardMaxItems") static var clipboardMaxItems: Int = 50
    @AppStorage("clipboardTrackImages") static var clipboardTrackImages: Bool = true

    // MARK: - Tmux

    @AppStorage("tmuxTerminalBundleID") static var tmuxTerminalBundleID: String = "com.apple.Terminal"
    @AppStorage("tmuxPersistSessions") static var tmuxPersistSessions: Bool = true
    @AppStorage("tmuxRestorePrograms") static var tmuxRestorePrograms: Bool = false

}

// MARK: - Appearance Presets

/// Comparable tuple of all preset-controlled appearance values.
typealias AppearanceValues = (
    Double, Double, Double, Double, Double, Double, Bool, Double
)

func == (lhs: AppearanceValues, rhs: AppearanceValues) -> Bool {
    lhs.0 == rhs.0 && lhs.1 == rhs.1 && lhs.2 == rhs.2 &&
    lhs.3 == rhs.3 && lhs.4 == rhs.4 && lhs.5 == rhs.5 &&
    lhs.6 == rhs.6 && lhs.7 == rhs.7
}

enum AppearancePreset: String, CaseIterable, Identifiable {
    case `default`
    case minimal
    case cozy
    case dense
    case glassmorphic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .default: "Default"
        case .minimal: "Minimal"
        case .cozy: "Cozy"
        case .dense: "Dense"
        case .glassmorphic: "Glassmorphic"
        }
    }

    var description: String {
        switch self {
        case .default: "Balanced defaults for everyday use"
        case .minimal: "Clean and understated, reduced visual noise"
        case .cozy: "Spacious layout with rounded, soft edges"
        case .dense: "Compact layout, maximum information density"
        case .glassmorphic: "Translucent glass effect with subtle shadows"
        }
    }

    var nookCornerRadius: Double {
        switch self {
        case .default: 20
        case .minimal: 12
        case .cozy: 28
        case .dense: 10
        case .glassmorphic: 24
        }
    }

    var widgetCornerRadius: Double {
        switch self {
        case .default: 12
        case .minimal: 8
        case .cozy: 16
        case .dense: 6
        case .glassmorphic: 14
        }
    }

    var widgetSpacing: Double {
        switch self {
        case .default: 8
        case .minimal: 6
        case .cozy: 12
        case .dense: 4
        case .glassmorphic: 8
        }
    }

    var widgetBackgroundOpacity: Double {
        switch self {
        case .default: 0.06
        case .minimal: 0.03
        case .cozy: 0.08
        case .dense: 0.05
        case .glassmorphic: 0.10
        }
    }

    var nookPadding: Double {
        switch self {
        case .default: 10
        case .minimal: 8
        case .cozy: 14
        case .dense: 4
        case .glassmorphic: 10
        }
    }

    var nookOpacity: Double {
        switch self {
        case .default: 1.0
        case .minimal: 0.85
        case .cozy: 1.0
        case .dense: 1.0
        case .glassmorphic: 0.7
        }
    }

    var shadowEnabled: Bool {
        switch self {
        case .default: true
        case .minimal: false
        case .cozy: true
        case .dense: false
        case .glassmorphic: true
        }
    }

    var shadowIntensity: Double {
        switch self {
        case .default: 1.0
        case .minimal: 0
        case .cozy: 0.8
        case .dense: 0
        case .glassmorphic: 1.5
        }
    }

    /// All preset-controlled values as a comparable tuple.
    var values: AppearanceValues {
        (nookCornerRadius, widgetCornerRadius, widgetSpacing,
         widgetBackgroundOpacity, nookPadding, nookOpacity,
         shadowEnabled, shadowIntensity)
    }
}

// MARK: - Indicator Presets

/// Comparable tuple of all preset-controlled indicator values.
typealias IndicatorValues = (
    Int, Double, Double,       // internet: ringCount, cycle, expansion
    Int, Int, Double, Double,  // nosleep: interval, ringCount, burstDuration, expansion
    Double, Double             // charging: pulseInterval, sweepSpeed
)

func == (lhs: IndicatorValues, rhs: IndicatorValues) -> Bool {
    lhs.0 == rhs.0 && lhs.1 == rhs.1 && lhs.2 == rhs.2 &&
    lhs.3 == rhs.3 && lhs.4 == rhs.4 && lhs.5 == rhs.5 &&
    lhs.6 == rhs.6 && lhs.7 == rhs.7 && lhs.8 == rhs.8
}

enum IndicatorPreset: String, CaseIterable, Identifiable {
    case subtle
    case standard
    case dramatic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .subtle: "Subtle"
        case .standard: "Standard"
        case .dramatic: "Dramatic"
        }
    }

    var description: String {
        switch self {
        case .subtle: "Minimal, understated effects"
        case .standard: "Balanced defaults"
        case .dramatic: "Bold, attention-grabbing effects"
        }
    }

    // Internet Offline
    var internetRingCount: Int { switch self { case .subtle: 2; case .standard: 3; case .dramatic: 5 } }
    var internetCycle: Double { switch self { case .subtle: 6.0; case .standard: 4.0; case .dramatic: 2.5 } }
    var internetExpansion: Double { switch self { case .subtle: 15; case .standard: 25; case .dramatic: 50 } }

    // Nosleep
    var nosleepInterval: Int { switch self { case .subtle: 5; case .standard: 1; case .dramatic: 1 } }
    var nosleepRingCount: Int { switch self { case .subtle: 1; case .standard: 2; case .dramatic: 4 } }
    var nosleepBurstDuration: Double { switch self { case .subtle: 3.0; case .standard: 5.0; case .dramatic: 7.0 } }
    var nosleepExpansion: Double { switch self { case .subtle: 20; case .standard: 45; case .dramatic: 70 } }

    // Charging
    var chargingPulseInterval: Double { switch self { case .subtle: 10.0; case .standard: 3.0; case .dramatic: 2.0 } }
    var chargingSweepSpeed: Double { switch self { case .subtle: 2.5; case .standard: 1.5; case .dramatic: 0.75 } }

    var values: IndicatorValues {
        (internetRingCount, internetCycle, internetExpansion,
         nosleepInterval, nosleepRingCount, nosleepBurstDuration, nosleepExpansion,
         chargingPulseInterval, chargingSweepSpeed)
    }
}
