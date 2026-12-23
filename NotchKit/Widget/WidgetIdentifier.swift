import Foundation

// MARK: - Widget Categories

/// Groups widgets in the settings sidebar and gallery for discoverability.
enum WidgetCategory: String, CaseIterable, Identifiable {
    case productivity
    case media
    case system
    case developer
    case community

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .productivity: "Productivity"
        case .media: "Media & Files"
        case .system: "System"
        case .developer: "Developer Tools"
        case .community: "Community"
        }
    }

    var systemImage: String {
        switch self {
        case .productivity: "checkmark.circle"
        case .media: "play.circle"
        case .system: "gearshape.2"
        case .developer: "terminal"
        case .community: "puzzlepiece.extension"
        }
    }
}

// MARK: - Widget Identifier

/// Stable identity for each widget type. The raw string value is persisted
/// in UserDefaults, so built-in identifiers must never change.
///
/// This is a struct rather than an enum so that third-party plugins can
/// create new identifiers at runtime without modifying this file.
struct WidgetIdentifier: RawRepresentable, Codable, Hashable, Identifiable, Sendable {
    let rawValue: String
    var id: String { rawValue }

    init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// Whether this identifier belongs to a built-in widget.
    var isBuiltIn: Bool {
        Self.allBuiltIn.contains(self)
    }
}

// MARK: - Built-In Identifiers

extension WidgetIdentifier {
    // Productivity
    static let calendar          = WidgetIdentifier(rawValue: "calendar")
    static let clipboardHistory  = WidgetIdentifier(rawValue: "clipboardHistory")
    static let notes             = WidgetIdentifier(rawValue: "notes")
    static let todoList          = WidgetIdentifier(rawValue: "todoList")
    static let pomodoro          = WidgetIdentifier(rawValue: "pomodoro")
    static let worldClock        = WidgetIdentifier(rawValue: "worldClock")
    static let countdown         = WidgetIdentifier(rawValue: "countdown")
    static let colorPicker       = WidgetIdentifier(rawValue: "colorPicker")
    static let currencyConverter = WidgetIdentifier(rawValue: "currencyConverter")
    static let stocksTicker      = WidgetIdentifier(rawValue: "stocksTicker")
    static let habitTracker      = WidgetIdentifier(rawValue: "habitTracker")

    // Media & Files
    static let mediaPlayer = WidgetIdentifier(rawValue: "mediaPlayer")
    static let fileTray    = WidgetIdentifier(rawValue: "fileTray")

    // System
    static let systemStats       = WidgetIdentifier(rawValue: "systemStats")
    static let quickToggles      = WidgetIdentifier(rawValue: "quickToggles")
    static let proxyTools        = WidgetIdentifier(rawValue: "proxyTools")
    static let tailscale         = WidgetIdentifier(rawValue: "tailscale")
    static let hotspot           = WidgetIdentifier(rawValue: "hotspot")
    static let mirror            = WidgetIdentifier(rawValue: "mirror")
    static let weather           = WidgetIdentifier(rawValue: "weather")
    static let quickApps         = WidgetIdentifier(rawValue: "quickApps")
    static let shortcuts         = WidgetIdentifier(rawValue: "shortcuts")
    static let batteryDetails    = WidgetIdentifier(rawValue: "batteryDetails")
    static let audioSwitcher     = WidgetIdentifier(rawValue: "audioSwitcher")
    static let bluetoothDevices  = WidgetIdentifier(rawValue: "bluetoothDevices")
    static let focusMode         = WidgetIdentifier(rawValue: "focusMode")
    static let usbCCable         = WidgetIdentifier(rawValue: "usbCCable")

    // Developer Tools
    static let claudeUsage    = WidgetIdentifier(rawValue: "claudeUsage")
    static let tmuxSessions   = WidgetIdentifier(rawValue: "tmuxSessions")
    static let docker         = WidgetIdentifier(rawValue: "docker")
    static let sshConnect     = WidgetIdentifier(rawValue: "sshConnect")
    static let portMonitor    = WidgetIdentifier(rawValue: "portMonitor")
    static let gitStatus      = WidgetIdentifier(rawValue: "gitStatus")
    static let homebrew       = WidgetIdentifier(rawValue: "homebrew")
    static let processTop     = WidgetIdentifier(rawValue: "processTop")
    static let kubernetesPods = WidgetIdentifier(rawValue: "kubernetesPods")
    static let backgroundJobs = WidgetIdentifier(rawValue: "backgroundJobs")
    static let cronViewer     = WidgetIdentifier(rawValue: "cronViewer")
    static let networkDebug   = WidgetIdentifier(rawValue: "networkDebug")
    static let remoteDesktop  = WidgetIdentifier(rawValue: "remoteDesktop")
    static let protonVPN      = WidgetIdentifier(rawValue: "protonVPN")
    static let networkMonitor = WidgetIdentifier(rawValue: "networkMonitor")

    /// All built-in widget identifiers.
    static let allBuiltIn: Set<WidgetIdentifier> = [
        .calendar, .clipboardHistory, .notes, .todoList, .pomodoro,
        .worldClock, .countdown, .colorPicker, .currencyConverter, .stocksTicker, .habitTracker,
        .mediaPlayer, .fileTray,
        .systemStats, .quickToggles, .proxyTools, .tailscale, .hotspot, .mirror, .weather, .quickApps, .shortcuts,
        .batteryDetails, .audioSwitcher, .bluetoothDevices, .focusMode, .usbCCable,
        .claudeUsage, .tmuxSessions, .docker, .sshConnect, .portMonitor, .gitStatus,
        .homebrew, .processTop, .kubernetesPods, .backgroundJobs, .cronViewer, .networkDebug,
        .remoteDesktop, .protonVPN, .networkMonitor,
    ]
}

// MARK: - Widget Metadata

/// Describes a widget's display properties and capabilities.
/// For built-in widgets this is provided at registration time from `builtInMetadata`.
/// For plugin widgets it is read from the plugin's manifest.json.
struct WidgetMetadata: Sendable {
    let displayName: String
    let systemImage: String
    let category: WidgetCategory
    let defaultCells: Int
    let hasSettings: Bool
    let supportsLiveActivity: Bool
    let author: String?
    let description: String?

    init(
        displayName: String,
        systemImage: String,
        category: WidgetCategory,
        defaultCells: Int,
        hasSettings: Bool = false,
        supportsLiveActivity: Bool = false,
        author: String? = nil,
        description: String? = nil
    ) {
        self.displayName = displayName
        self.systemImage = systemImage
        self.category = category
        self.defaultCells = defaultCells
        self.hasSettings = hasSettings
        self.supportsLiveActivity = supportsLiveActivity
        self.author = author
        self.description = description
    }

    var sizeLabel: String {
        switch defaultCells {
        case 1: "Small"
        case 2: "Medium"
        default: "Large"
        }
    }
}

// MARK: - Built-In Metadata

extension WidgetMetadata {
    /// Metadata for all built-in widgets, replacing the old enum computed properties.
    static let builtIn: [WidgetIdentifier: WidgetMetadata] = [
        // Productivity
        .calendar:          WidgetMetadata(displayName: "Calendar",       systemImage: "calendar",                              category: .productivity, defaultCells: 2, supportsLiveActivity: true),
        .clipboardHistory:  WidgetMetadata(displayName: "Clipboard",      systemImage: "doc.on.clipboard",                      category: .productivity, defaultCells: 2, hasSettings: true),
        .notes:             WidgetMetadata(displayName: "Notes",          systemImage: "note.text",                             category: .productivity, defaultCells: 3),
        .todoList:          WidgetMetadata(displayName: "To-Do List",     systemImage: "checkmark.circle",                      category: .productivity, defaultCells: 2),
        .pomodoro:          WidgetMetadata(displayName: "Pomodoro",       systemImage: "timer",                                 category: .productivity, defaultCells: 1, supportsLiveActivity: true),
        .worldClock:        WidgetMetadata(displayName: "World Clock",    systemImage: "globe",                                 category: .productivity, defaultCells: 1, hasSettings: true),
        .countdown:         WidgetMetadata(displayName: "Countdown",      systemImage: "hourglass",                             category: .productivity, defaultCells: 1, hasSettings: true),
        .colorPicker:       WidgetMetadata(displayName: "Color Picker",   systemImage: "eyedropper",                            category: .productivity, defaultCells: 1),
        .currencyConverter: WidgetMetadata(displayName: "Currency",       systemImage: "dollarsign.arrow.circlepath",            category: .productivity, defaultCells: 2, hasSettings: true),
        .stocksTicker:      WidgetMetadata(displayName: "Stocks",         systemImage: "chart.line.uptrend.xyaxis",             category: .productivity, defaultCells: 2, hasSettings: true),
        .habitTracker:      WidgetMetadata(displayName: "Habits",         systemImage: "flame",                                 category: .productivity, defaultCells: 2),

        // Media & Files
        .mediaPlayer:       WidgetMetadata(displayName: "Media Player",   systemImage: "music.note",                            category: .media,       defaultCells: 3, hasSettings: true,  supportsLiveActivity: true),
        .fileTray:          WidgetMetadata(displayName: "File Tray",      systemImage: "tray.and.arrow.down",                   category: .media,       defaultCells: 2, supportsLiveActivity: true),

        // System
        .systemStats:       WidgetMetadata(displayName: "System Stats",   systemImage: "cpu",                                   category: .system,      defaultCells: 2, supportsLiveActivity: true),
        .quickToggles:      WidgetMetadata(displayName: "Quick Toggles",  systemImage: "slider.horizontal.3",                   category: .system,      defaultCells: 1, hasSettings: true),
        .proxyTools:        WidgetMetadata(displayName: "Proxy Tools",    systemImage: "network.badge.shield.half.filled",      category: .system,      defaultCells: 2, hasSettings: true,  supportsLiveActivity: true),
        .tailscale:         WidgetMetadata(displayName: "Tailscale",      systemImage: "network",                               category: .system,      defaultCells: 1, supportsLiveActivity: true),
        .hotspot:           WidgetMetadata(displayName: "Hotspot",        systemImage: "antenna.radiowaves.left.and.right",     category: .system,      defaultCells: 1, hasSettings: true,  supportsLiveActivity: true),
        .mirror:            WidgetMetadata(displayName: "Mirror",         systemImage: "camera",                                category: .system,      defaultCells: 2),
        .weather:           WidgetMetadata(displayName: "Weather",        systemImage: "cloud.sun",                             category: .system,      defaultCells: 1, supportsLiveActivity: true),
        .quickApps:         WidgetMetadata(displayName: "Quick Apps",     systemImage: "square.grid.2x2",                       category: .system,      defaultCells: 1),
        .shortcuts:         WidgetMetadata(displayName: "Shortcuts",      systemImage: "command.square",                        category: .system,      defaultCells: 1),
        .batteryDetails:    WidgetMetadata(displayName: "Battery",        systemImage: "battery.100percent",                    category: .system,      defaultCells: 1),
        .audioSwitcher:     WidgetMetadata(displayName: "Audio",          systemImage: "hifispeaker.2",                         category: .system,      defaultCells: 1),
        .bluetoothDevices:  WidgetMetadata(displayName: "Bluetooth",      systemImage: "wave.3.right",                          category: .system,      defaultCells: 2),
        .focusMode:         WidgetMetadata(displayName: "Focus",          systemImage: "moon.fill",                             category: .system,      defaultCells: 1),
        .usbCCable:         WidgetMetadata(displayName: "USB-C Cable",    systemImage: "cable.connector",                       category: .system,      defaultCells: 2, supportsLiveActivity: true, description: "Type, speed and power rating of connected USB-C cables, read from the cable e-marker and the negotiated link."),

        // Developer Tools
        .claudeUsage:       WidgetMetadata(displayName: "Claude Usage",   systemImage: "sparkles",                              category: .developer,   defaultCells: 1, hasSettings: true, supportsLiveActivity: true, description: "Claude Code's real 5-hour rate-limit usage — the same figure its statusline shows — with a red warning past a configurable threshold."),
        .tmuxSessions:      WidgetMetadata(displayName: "Tmux Sessions",  systemImage: "terminal",                              category: .developer,   defaultCells: 2, hasSettings: true),
        .docker:            WidgetMetadata(displayName: "Docker",         systemImage: "shippingbox",                           category: .developer,   defaultCells: 2, hasSettings: true),
        .sshConnect:        WidgetMetadata(displayName: "SSH Connect",    systemImage: "lock.shield",                           category: .developer,   defaultCells: 2, hasSettings: true),
        .portMonitor:       WidgetMetadata(displayName: "Port Monitor",   systemImage: "network",                               category: .developer,   defaultCells: 2, hasSettings: true),
        .gitStatus:         WidgetMetadata(displayName: "Git Status",     systemImage: "arrow.triangle.branch",                 category: .developer,   defaultCells: 2, hasSettings: true),
        .homebrew:          WidgetMetadata(displayName: "Homebrew",       systemImage: "mug",                                   category: .developer,   defaultCells: 1),
        .processTop:        WidgetMetadata(displayName: "Process Top",    systemImage: "chart.bar",                             category: .developer,   defaultCells: 2),
        .kubernetesPods:    WidgetMetadata(displayName: "Kubernetes Pods", systemImage: "helm",                                 category: .developer,   defaultCells: 2, hasSettings: true),
        .backgroundJobs:    WidgetMetadata(displayName: "Background Jobs", systemImage: "gearshape.arrow.triangle.2.circlepath", category: .developer,   defaultCells: 2),
        .cronViewer:        WidgetMetadata(displayName: "Cron & Agents",  systemImage: "clock.arrow.2.circlepath",              category: .developer,   defaultCells: 2),
        .networkDebug:      WidgetMetadata(displayName: "Network Debug",  systemImage: "antenna.radiowaves.left.and.right",     category: .developer,   defaultCells: 1, hasSettings: true),
        .remoteDesktop:     WidgetMetadata(displayName: "Remote Desktop", systemImage: "desktopcomputer",                        category: .developer,   defaultCells: 2, hasSettings: true, supportsLiveActivity: true),
        .protonVPN:         WidgetMetadata(displayName: "ProtonVPN",      systemImage: "shield.checkered",                     category: .system,      defaultCells: 1, supportsLiveActivity: true),
        .networkMonitor:    WidgetMetadata(displayName: "Net Monitor",    systemImage: "network",                              category: .system,      defaultCells: 1, hasSettings: true, supportsLiveActivity: true),
    ]
}
