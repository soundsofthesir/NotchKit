import AppKit
import Foundation
import Observation
import os

/// Manages the plugin lifecycle: discovery, loading, registration into WidgetRegistry.
@Observable
final class PluginManager {

    struct PluginError: Identifiable {
        let id = UUID()
        let fileName: String
        let reason: String
    }

    var loadedPlugins: [PluginLoader.LoadedPlugin] = []
    var loadErrors: [PluginError] = []
    var pluginDirectory: URL { PluginLoader.pluginsDirectory }

    private let loader = PluginLoader()

    /// Discover and load all plugins from the plugins directory.
    func loadAll() {
        let result = loader.discoverPluginsWithErrors()
        loadedPlugins = result.plugins
        loadErrors = result.errors.map { PluginError(fileName: $0.fileName, reason: $0.reason) }
        Logger.widget.info("PluginManager: \(self.loadedPlugins.count) plugins loaded, \(self.loadErrors.count) errors")
    }

    /// Register all loaded plugins as widgets in the given registry.
    func registerAll(into registry: WidgetRegistry) {
        for plugin in loadedPlugins {
            let id = plugin.widgetIdentifier

            // Skip if a widget with this identifier is already registered (built-in takes priority)
            if registry.registered[id] != nil {
                Logger.widget.warning("Plugin \(plugin.manifest.identifier) conflicts with existing widget, skipping")
                continue
            }

            let widget = loader.createWidget(for: plugin)
            let metadata = plugin.metadata
            registry.register(widget, metadata: metadata)
            Logger.widget.info("Registered plugin widget: \(plugin.manifest.name)")
        }
    }

    /// Install a plugin from a local URL and refresh.
    func install(from url: URL) {
        do {
            try loader.installPlugin(from: url)
            loadAll()
        } catch {
            Logger.widget.error("Plugin install failed: \(error.localizedDescription)")
        }
    }

    /// Uninstall a plugin and remove it from the loaded list.
    func uninstall(_ plugin: PluginLoader.LoadedPlugin) {
        do {
            try loader.uninstallPlugin(plugin)
            loadedPlugins.removeAll { $0.manifest.identifier == plugin.manifest.identifier }
        } catch {
            Logger.widget.error("Plugin uninstall failed: \(error.localizedDescription)")
        }
    }

    /// Open the plugins directory in Finder.
    func revealPluginsDirectory() {
        NSWorkspace.shared.open(pluginDirectory)
    }
}
