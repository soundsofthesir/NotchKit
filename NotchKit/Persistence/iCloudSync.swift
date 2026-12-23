import Foundation
import os

/// Syncs selected UserDefaults keys to NSUbiquitousKeyValueStore (iCloud KVS).
/// Provides cross-device settings sync with last-write-wins conflict resolution.
final class iCloudSyncManager: NSObject {

    /// Keys to sync across devices.
    private static let syncKeys: [String] = [
        "enabledWidgets",
        "allowGestures",
        "swipeMediaControl",
        "invertMediaSwipe",
        "hoverToOpen",
        "albumCornerRadius",
        "clipboardMaxItems",
        "nookWidth",
        "nookHeight",
        "notchWidthAdjust",
        "notchHeightAdjust",
        "quickAppBundleIDs",
        "selectedShortcuts"
    ]

    private let cloud = NSUbiquitousKeyValueStore.default
    private let local = UserDefaults.standard

    // MARK: - Lifecycle

    func start() {
        // Pull remote values on launch
        cloud.synchronize()
        pullFromCloud()

        // Observe remote changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(cloudDidChange),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: cloud
        )

        // Observe local changes and push
        for key in Self.syncKeys {
            local.addObserver(self, forKeyPath: key, options: .new, context: nil)
        }

        Logger.app.info("iCloud sync started (\(Self.syncKeys.count) keys)")
    }

    func stop() {
        NotificationCenter.default.removeObserver(self)
        for key in Self.syncKeys {
            local.removeObserver(self, forKeyPath: key)
        }
    }

    // MARK: - Pull (cloud -> local)

    private func pullFromCloud() {
        let cloudDict = cloud.dictionaryRepresentation
        for key in Self.syncKeys {
            if let value = cloudDict[key] {
                local.set(value, forKey: key)
            }
        }
    }

    @objc private func cloudDidChange(_ notification: Notification) {
        pullFromCloud()
        Logger.app.info("iCloud settings received")
    }

    // MARK: - Push (local -> cloud)

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        guard let key = keyPath, Self.syncKeys.contains(key) else { return }
        if let value = local.object(forKey: key) {
            cloud.set(value, forKey: key)
            cloud.synchronize()
        }
    }
}
