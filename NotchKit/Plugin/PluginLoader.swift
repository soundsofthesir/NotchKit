import AppKit
import SwiftUI
import os

/// Discovers and loads third-party .nookwidget bundles from the plugins directory.
///
/// Supports two formats:
/// - `"web"`: HTML/CSS/JS widgets rendered in WKWebView
/// - `"native"`: Compiled Swift bundles (future — Phase 5)
///
/// Plugin bundles must contain a manifest.json with metadata.
final class PluginLoader {

    /// Directory where plugin bundles are stored.
    static var pluginsDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("NotchKit/Plugins", isDirectory: true)
    }

    // MARK: - Manifest

    struct PluginManifest: Codable {
        let format: String?          // "web" or "native"; nil treated as "web"
        let formatVersion: Int?
        let identifier: String
        let name: String
        let version: String
        let author: String
        let description: String?
        let systemImage: String?
        let category: String?
        let defaultCells: Int?
        let minCells: Int?
        let maxCells: Int?
        let permissions: [String]?
        let settings: Bool?
        let liveActivity: Bool?
        let homepage: String?
        let license: String?
    }

    // MARK: - Loaded Plugin

    struct LoadedPlugin {
        let manifest: PluginManifest
        let url: URL

        /// Create a WidgetMetadata from the manifest.
        var metadata: WidgetMetadata {
            let cat: WidgetCategory
            switch manifest.category {
            case "productivity": cat = .productivity
            case "media":        cat = .media
            case "system":       cat = .system
            case "developer":    cat = .developer
            default:             cat = .community
            }

            return WidgetMetadata(
                displayName: manifest.name,
                systemImage: manifest.systemImage ?? "puzzlepiece.extension",
                category: cat,
                defaultCells: manifest.defaultCells ?? 2,
                hasSettings: manifest.settings ?? false,
                supportsLiveActivity: manifest.liveActivity ?? false,
                author: manifest.author,
                description: manifest.description
            )
        }

        /// Create a WidgetIdentifier from the manifest.
        var widgetIdentifier: WidgetIdentifier {
            WidgetIdentifier(rawValue: manifest.identifier)
        }

        /// Create a WidgetSize from the manifest.
        var widgetSize: WidgetSize {
            WidgetSize(
                minCells: manifest.minCells ?? 1,
                maxCells: manifest.maxCells ?? 6,
                preferredCells: manifest.defaultCells ?? 2
            )
        }
    }

    // MARK: - Discovery

    struct LoadError {
        let fileName: String
        let reason: String
    }

    struct DiscoveryResult {
        let plugins: [LoadedPlugin]
        let errors: [LoadError]
    }

    /// Discover all .nookwidget bundles in the plugins directory.
    func discoverPlugins() -> [LoadedPlugin] {
        discoverPluginsWithErrors().plugins
    }

    /// Discover plugins and collect errors for failed loads.
    func discoverPluginsWithErrors() -> DiscoveryResult {
        let dir = Self.pluginsDirectory

        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        ) else {
            return DiscoveryResult(plugins: [], errors: [])
        }

        var plugins: [LoadedPlugin] = []
        var errors: [LoadError] = []

        for url in contents where url.pathExtension == "nookwidget" {
            if let plugin = loadPlugin(at: url) {
                plugins.append(plugin)
            } else {
                let reason = diagnoseFailure(at: url)
                errors.append(LoadError(fileName: url.lastPathComponent, reason: reason))
            }
        }

        Logger.widget.info("Discovered \(plugins.count) plugin(s), \(errors.count) error(s)")
        return DiscoveryResult(plugins: plugins, errors: errors)
    }

    /// Determine why a plugin failed to load.
    private func diagnoseFailure(at url: URL) -> String {
        let manifestURL = url.appendingPathComponent("manifest.json")
        guard FileManager.default.fileExists(atPath: manifestURL.path) else {
            return "Missing manifest.json"
        }
        guard let data = try? Data(contentsOf: manifestURL) else {
            return "Cannot read manifest.json"
        }
        guard let manifest = try? JSONDecoder().decode(PluginManifest.self, from: data) else {
            return "Invalid manifest.json format"
        }
        let format = manifest.format ?? "web"
        if format == "native" { return "Native plugins not yet supported" }
        if format == "web" {
            let indexURL = url.appendingPathComponent("index.html")
            if !FileManager.default.fileExists(atPath: indexURL.path) {
                return "Missing index.html"
            }
        }
        return "Unknown error"
    }

    // MARK: - Loading

    private func loadPlugin(at url: URL) -> LoadedPlugin? {
        let manifestURL = url.appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: manifestURL),
              let manifest = try? JSONDecoder().decode(PluginManifest.self, from: data) else {
            Logger.widget.warning("Plugin at \(url.lastPathComponent) has no valid manifest.json")
            return nil
        }

        let format = manifest.format ?? "web"

        switch format {
        case "web":
            // Verify index.html exists
            let indexURL = url.appendingPathComponent("index.html")
            guard FileManager.default.fileExists(atPath: indexURL.path) else {
                Logger.widget.warning("Web plugin \(url.lastPathComponent) missing index.html")
                return nil
            }
        case "native":
            // Native plugins will be loaded in Phase 5
            Logger.widget.info("Skipping native plugin \(manifest.name) (not yet supported)")
            return nil
        default:
            Logger.widget.warning("Unknown plugin format '\(format)' in \(url.lastPathComponent)")
            return nil
        }

        Logger.widget.info("Loaded plugin: \(manifest.name) v\(manifest.version) by \(manifest.author)")
        return LoadedPlugin(manifest: manifest, url: url)
    }

    // MARK: - Create Widget

    /// Creates a NookWidget adapter for a loaded plugin.
    func createWidget(for plugin: LoadedPlugin) -> WebWidgetAdapter {
        let permissions = Set(plugin.manifest.permissions ?? [])
        let bridge = WebWidgetBridge(identifier: plugin.manifest.identifier, permissions: permissions)

        return WebWidgetAdapter(
            pluginIdentifier: plugin.widgetIdentifier,
            pluginSize: plugin.widgetSize,
            bundleURL: plugin.url,
            bridge: bridge,
            hasSettingsPage: plugin.manifest.settings ?? false
        )
    }

    // MARK: - Install / Uninstall

    func installPlugin(from sourceURL: URL) throws {
        let dest = Self.pluginsDirectory.appendingPathComponent(sourceURL.lastPathComponent)
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.copyItem(at: sourceURL, to: dest)
        Logger.widget.info("Plugin installed: \(sourceURL.lastPathComponent)")
    }

    func uninstallPlugin(_ plugin: LoadedPlugin) throws {
        try FileManager.default.removeItem(at: plugin.url)
        Logger.widget.info("Plugin uninstalled: \(plugin.manifest.name)")
    }
}
