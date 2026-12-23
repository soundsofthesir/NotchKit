import AppKit
import Observation
import os

/// Manages the list of quick-launch apps and handles launching them.
@Observable
final class QuickAppsManager {

    /// Persisted app bundle identifiers.
    var appBundleIDs: [String] = [] {
        didSet { persist() }
    }

    /// Resolved app info for display.
    var apps: [AppInfo] = []

    struct AppInfo: Identifiable {
        let bundleID: String
        let name: String
        let icon: NSImage
        var id: String { bundleID }
    }

    // MARK: - Lifecycle

    func start() {
        load()
        resolveApps()
    }

    // MARK: - App Management

    func addApp(bundleID: String) {
        guard !appBundleIDs.contains(bundleID) else { return }
        appBundleIDs.append(bundleID)
        resolveApps()
    }

    func removeApp(bundleID: String) {
        appBundleIDs.removeAll { $0 == bundleID }
        resolveApps()
    }

    func move(from source: IndexSet, to destination: Int) {
        appBundleIDs.move(fromOffsets: source, toOffset: destination)
        resolveApps()
    }

    // MARK: - Launch

    func launch(bundleID: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            Logger.widget.error("Cannot find app: \(bundleID)")
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: .init()) { _, error in
            if let error {
                Logger.widget.error("Failed to launch \(bundleID): \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Resolution

    private func resolveApps() {
        apps = appBundleIDs.compactMap { bundleID in
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
                return nil
            }
            let name = FileManager.default.displayName(atPath: url.path)
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            icon.size = NSSize(width: 32, height: 32)
            return AppInfo(bundleID: bundleID, name: name, icon: icon)
        }
    }

    // MARK: - Persistence

    private static let key = "quickAppBundleIDs"

    private func load() {
        appBundleIDs = UserDefaults.standard.stringArray(forKey: Self.key) ?? defaultApps
    }

    private func persist() {
        UserDefaults.standard.set(appBundleIDs, forKey: Self.key)
    }

    private var defaultApps: [String] {
        [
            "com.apple.Safari",
            "com.apple.finder",
            "com.apple.mail",
            "com.apple.Notes",
            "com.apple.Music",
            "com.apple.Terminal"
        ]
    }
}
