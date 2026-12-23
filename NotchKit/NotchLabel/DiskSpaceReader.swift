import Foundation
import os

/// Capacity snapshot for a mounted volume.
struct DiskSpace: Equatable {
    let free: Int64
    let total: Int64

    var used: Int64 { max(0, total - free) }

    var usedFraction: Double {
        total > 0 ? Double(used) / Double(total) : 0
    }
}

/// Reads free/total capacity for a volume.
///
/// Deliberately different from `SystemStatsManager.readDisk()`, which uses
/// `attributesOfFileSystem(.systemFreeSize)`. That value excludes purgeable
/// space and so under-reports by tens of GB against what Finder and About This
/// Mac show. `volumeAvailableCapacityForImportantUsage` is the figure those
/// surfaces display -- the right one for a label the user reads as "23GB" and
/// expects to match Finder. SystemStatsManager is left alone: it drives a
/// used-% gauge, where the distinction barely moves the needle.
enum DiskSpaceReader {

    /// The boot volume. Taking a URL rather than hardcoding this keeps a
    /// per-volume picker a settings-only change later.
    static let bootVolume = URL(fileURLWithPath: "/")

    static func read(volume: URL = bootVolume) -> DiskSpace? {
        if let space = readImportantUsage(volume: volume) {
            return space
        }
        return readFileSystemAttributes(volume: volume)
    }

    // MARK: - Preferred path

    private static func readImportantUsage(volume: URL) -> DiskSpace? {
        let keys: Set<URLResourceKey> = [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeTotalCapacityKey
        ]

        guard let values = try? volume.resourceValues(forKeys: keys),
              let available = values.volumeAvailableCapacityForImportantUsage,
              let total = values.volumeTotalCapacity,
              total > 0 else {
            return nil
        }

        return DiskSpace(free: available, total: Int64(total))
    }

    // MARK: - Fallback

    /// Used when a volume does not vend the importantUsage key (some network
    /// and disk-image mounts). Reports raw free bytes, so it can read lower than
    /// Finder -- still far better than showing nothing.
    private static func readFileSystemAttributes(volume: URL) -> DiskSpace? {
        guard let attrs = try? FileManager.default.attributesOfFileSystem(forPath: volume.path),
              let total = attrs[.systemSize] as? Int64,
              let free = attrs[.systemFreeSize] as? Int64,
              total > 0 else {
            Logger.app.warning("DiskSpaceReader: no capacity for \(volume.path, privacy: .public)")
            return nil
        }

        return DiskSpace(free: free, total: total)
    }
}
