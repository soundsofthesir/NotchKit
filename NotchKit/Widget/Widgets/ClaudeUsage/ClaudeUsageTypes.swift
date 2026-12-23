import Foundation

/// One reading of the account's real Claude Code rate-limit usage, as
/// reported by Anthropic's backend via the statusline cache.
struct ClaudeUsageSnapshot: Equatable {
    /// 0–100. The number shown in `claude`'s own statusline / `/usage`.
    var fiveHourPercent: Double?
    /// 0–100. Secondary long-window figure, shown as context.
    var sevenDayPercent: Double?
    /// When the 5-hour window resets and usage drops back toward 0.
    var fiveHourResetsAt: Date?
    /// When the cache file was last written (i.e. when a statusline last rendered).
    var updated: Date?
}

/// UserDefaults keys shared between the notch line and the widget settings.
enum ClaudeUsageDefaults {
    /// Stored as a percentage (50–100), default 85.
    static let redThreshold = "claudeUsageRedThreshold"
    static let indicatorEnabled = "claudeUsageIndicatorEnabled"
    /// "battery" | "claude" — which notch line wins when both are eligible.
    static let linePriority = "notchLinePriority"
    /// When true, critical usage shows even if battery has priority.
    static let criticalOverride = "claudeUsageCriticalOverride"

    /// Red threshold as a 0–1 fraction (default 0.85).
    static var redThresholdFraction: Double {
        let stored = UserDefaults.standard.double(forKey: redThreshold)
        return (stored > 0 ? stored : 85) / 100.0
    }
}
