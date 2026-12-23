import Foundation
import Observation
import os

/// Reads the real Claude Code rate-limit usage from
/// `~/.claude/rate-limit-cache.json` -- a small JSON file that
/// `~/.claude/statusline-command.sh` writes on every statusline render.
///
/// This is the exact `rate_limits.five_hour.used_percentage` figure Claude
/// Code's own statusline and `/usage` show, computed server-side by
/// Anthropic from the account's real rate-limit state. There is no local way
/// to derive this number from transcripts -- token-counting against a guessed
/// plan budget was tried first and was wrong, sometimes by 60+ points, because
/// the actual per-plan budgets aren't published. The cache file is the only
/// source of truth available outside a live `claude` session.
///
/// Requires the statusline cache-write block in `statusline-command.sh` (see
/// that script). Without it, or before any Claude Code session has rendered
/// its statusline since install, the file doesn't exist and the widget shows
/// its unavailable state.
@Observable
final class ClaudeUsageManager {

    private(set) var snapshot = ClaudeUsageSnapshot()
    private(set) var isAvailable = false

    /// 0.0–1.0+ fraction of the 5-hour rate limit consumed.
    var usageFraction: Double { (snapshot.fiveHourPercent ?? 0) / 100 }

    /// The cache can go stale if no Claude Code session has rendered a
    /// statusline recently -- and unlike a simple counter, the real
    /// percentage keeps drifting server-side as old usage ages out of the
    /// window, so an old reading isn't just outdated, it's actively wrong.
    var isStale: Bool {
        guard let updated = snapshot.updated else { return true }
        return Date().timeIntervalSince(updated) > Self.staleAfter
    }

    private static let pollInterval: TimeInterval = 15
    private static let staleAfter: TimeInterval = 15 * 60

    /// Fixed duration of the rate-limit window (matches the "five_hour" limit
    /// type). `resets_at` gives the window's end; the start isn't published,
    /// so this constant is what turns "time remaining" into a fill fraction.
    static let fiveHourWindowSeconds: TimeInterval = 5 * 3600

    /// Seconds until the 5-hour window resets, or nil with no reset time
    /// cached. Not clamped to zero -- the view decides how to present a
    /// window that should have already reset but hasn't refreshed yet.
    var timeUntilReset: TimeInterval? {
        guard let resetsAt = snapshot.fiveHourResetsAt else { return nil }
        return resetsAt.timeIntervalSinceNow
    }

    /// 0–1 fraction of the window elapsed since the last reset -- fills left
    /// to right as the window progresses, full right as it's about to reset.
    var resetProgress: Double {
        guard let remaining = timeUntilReset else { return 0 }
        let clamped = min(max(remaining, 0), Self.fiveHourWindowSeconds)
        return 1 - (clamped / Self.fiveHourWindowSeconds)
    }

    private var pollTimer: Timer?

    private let cacheURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude")
        .appendingPathComponent("rate-limit-cache.json")

    // MARK: - Lifecycle

    func start() {
        guard pollTimer == nil else { return }
        refresh()
        pollTimer = Timer.scheduledTimer(withTimeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    // MARK: - Refresh

    func refresh() {
        let url = cacheURL
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let result = Self.readCache(at: url)
            DispatchQueue.main.async {
                guard let self else { return }
                if let result {
                    self.snapshot = result
                    self.isAvailable = result.fiveHourPercent != nil
                } else {
                    self.isAvailable = false
                }
            }
        }
    }

    private static func readCache(at url: URL) -> ClaudeUsageSnapshot? {
        guard let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let rateLimits = obj["rate_limits"] as? [String: Any] ?? [:]
        let fiveHourBlock = rateLimits["five_hour"] as? [String: Any]
        let fiveHour = fiveHourBlock?["used_percentage"] as? Double
        let sevenDay = (rateLimits["seven_day"] as? [String: Any])?["used_percentage"] as? Double
        // resets_at is Unix seconds; go through NSNumber since JSONSerialization
        // may hand back an Int or Double depending on how it was encoded.
        let resetsAt = (fiveHourBlock?["resets_at"] as? NSNumber)
            .map { Date(timeIntervalSince1970: $0.doubleValue) }
        let updated = (obj["updated"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) }

        var snapshot = ClaudeUsageSnapshot()
        snapshot.fiveHourPercent = fiveHour
        snapshot.sevenDayPercent = sevenDay
        snapshot.fiveHourResetsAt = resetsAt
        snapshot.updated = updated
        return snapshot
    }
}
