import Foundation
import Observation
import os

/// Supplies the values behind the notch label.
///
/// Deliberately thin. Most sources come from managers that already sample on
/// their own schedule, so this owns a timer only for the point-read sources
/// (disk, uptime) -- and a slow one, since neither moves meaningfully inside a
/// minute. CPU, memory and battery arrive through @Observable managers.
///
/// Note what this type does *not* do: it never renders the final string. Reading
/// an @Observable property only registers a dependency when the read happens
/// inside a SwiftUI body, so the label view resolves tokens itself and the
/// per-second CPU tick re-renders it for free. A stored `displayText` updated
/// from a timer here would silently stop updating for every live source.
@MainActor
@Observable
final class NotchLabelManager {

    // MARK: - Sampled values

    /// Boot volume capacity. Refreshed on the slow timer.
    private(set) var diskSpace: DiskSpace?

    /// Seconds since boot, sampled on the slow timer rather than read inline so
    /// that a change actually notifies observers.
    private(set) var uptimeSeconds: TimeInterval = 0

    // MARK: - Dependencies

    private let stats: SystemStatsManager
    private let power: PowerMonitor

    // MARK: - State

    private var timer: Timer?
    private var defaultsObserver: NSObjectProtocol?
    private var isRunning = false
    private var claimedStatsConsumer = false

    /// Last configuration we applied, so the (very chatty) UserDefaults change
    /// notification only triggers a rebuild when something relevant moved.
    private var lastEnabled = false
    private var lastSource: NotchLabelSource = .fallback

    init(stats: SystemStatsManager, power: PowerMonitor) {
        self.stats = stats
        self.power = power
    }

    // MARK: - Settings

    private var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: "notchLabelEnabled")
    }

    private var source: NotchLabelSource {
        NotchLabelSource.from(UserDefaults.standard.string(forKey: "notchLabelSource") ?? "")
    }

    // MARK: - Lifecycle

    func start() {
        guard !isRunning else { return }
        isRunning = true

        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: UserDefaults.standard,
            queue: .main
        ) { [weak self] _ in
            // Delivered on `.main`; assumeIsolated makes the @MainActor call
            // compiler-checked without an async hop.
            MainActor.assumeIsolated { self?.reconfigureIfNeeded() }
        }

        applyConfiguration()
        Logger.app.info("NotchLabelManager started")
    }

    func stop() {
        isRunning = false
        if let defaultsObserver {
            NotificationCenter.default.removeObserver(defaultsObserver)
        }
        defaultsObserver = nil
        teardownSampling()
    }

    /// Pause sampling for system sleep. Paired with `resume()`.
    func suspend() {
        teardownSampling()
    }

    func resume() {
        guard isRunning else { return }
        applyConfiguration()
    }

    // MARK: - Configuration

    /// Rebuild the timer and the shared-sampler claim to match current settings.
    private func applyConfiguration() {
        guard isRunning else { return }

        timer?.invalidate()
        timer = nil

        lastEnabled = isEnabled
        lastSource = source

        guard lastEnabled else {
            releaseStatsConsumer()
            return
        }

        // CPU and memory come from a sampler the label does not own: the System
        // Stats widget does, and the user can enable the label without the
        // widget. Claim a consumer slot so it runs for us too, and release it as
        // soon as the source stops needing it.
        if lastSource.needsSystemStats {
            claimStatsConsumer()
        } else {
            releaseStatsConsumer()
        }

        if let interval = lastSource.refreshInterval {
            timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }

        refresh()
    }

    private func reconfigureIfNeeded() {
        guard isRunning, isEnabled != lastEnabled || source != lastSource else { return }
        applyConfiguration()
    }

    private func teardownSampling() {
        timer?.invalidate()
        timer = nil
        releaseStatsConsumer()
    }

    // MARK: - Refresh

    /// Re-read the point-read sources. The live sources need nothing here.
    func refresh() {
        guard isRunning, isEnabled else { return }

        switch source {
        case .freeStorage:
            diskSpace = DiskSpaceReader.read()
        case .uptime:
            uptimeSeconds = ProcessInfo.processInfo.systemUptime
        case .memory, .cpu, .battery:
            break
        }
    }

    // MARK: - Tokens

    /// Resolved tokens for a source, or nil when it has nothing to report --
    /// which hides the label rather than showing a placeholder, matching how the
    /// Claude usage line gates on `isAvailable`.
    ///
    /// Call this from a view body: the @Observable reads inside are what make the
    /// label re-render when the underlying value moves.
    func tokens(for source: NotchLabelSource) -> NotchLabelTokens? {
        switch source {
        case .freeStorage:
            guard let space = diskSpace else { return nil }
            return NotchLabelTokens(
                free: NotchLabelFormat.bytes(space.free),
                used: NotchLabelFormat.bytes(space.used),
                total: NotchLabelFormat.bytes(space.total),
                percent: NotchLabelFormat.percent(fraction: space.usedFraction)
            )

        case .memory:
            guard stats.memoryTotalGB > 0 else { return nil }
            let total = Int64(stats.memoryTotalGB * bytesPerGB)
            let used = Int64(stats.memoryUsedGB * bytesPerGB)
            return NotchLabelTokens(
                free: NotchLabelFormat.bytes(total - used),
                used: NotchLabelFormat.bytes(used),
                total: NotchLabelFormat.bytes(total),
                percent: NotchLabelFormat.percent(fraction: stats.memoryUsed)
            )

        case .cpu:
            guard stats.isSampling else { return nil }
            return NotchLabelTokens(percent: NotchLabelFormat.percent(fraction: stats.cpuUsage))

        case .battery:
            guard power.hasBattery, power.batteryLevel >= 0 else { return nil }
            return NotchLabelTokens(
                percent: NotchLabelFormat.percent(fraction: Double(power.batteryLevel) / 100)
            )

        case .uptime:
            guard uptimeSeconds > 0 else { return nil }
            return NotchLabelTokens(uptime: NotchLabelFormat.uptime(seconds: uptimeSeconds))
        }
    }

    /// Memory is reported in binary GB by SystemStatsManager; convert back to raw
    /// bytes so the shared byte formatter can apply its own (decimal) units.
    private let bytesPerGB: Double = 1_073_741_824

    // MARK: - Shared sampler claim

    private func claimStatsConsumer() {
        guard !claimedStatsConsumer else { return }
        claimedStatsConsumer = true
        stats.start(consumer: .notchLabel)
    }

    private func releaseStatsConsumer() {
        guard claimedStatsConsumer else { return }
        claimedStatsConsumer = false
        stats.stop(consumer: .notchLabel)
    }
}
