import SwiftUI

/// Settings tab for managing installed plugins and discovering new ones.
struct PluginGalleryView: View {

    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Plugins")
                        .font(.title2.bold())
                    Text("Install community widgets to extend your nook")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    appState.pluginManager.revealPluginsDirectory()
                } label: {
                    Label("Open Plugins Folder", systemImage: "folder")
                        .font(.system(size: 11))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            Divider()
                .padding(.horizontal, 20)

            // Installed plugins
            let plugins = appState.pluginManager.loadedPlugins

            let errors = appState.pluginManager.loadErrors

            if plugins.isEmpty && errors.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(spacing: 1) {
                        ForEach(plugins, id: \.manifest.identifier) { plugin in
                            pluginRow(plugin)
                        }

                        if !errors.isEmpty {
                            ForEach(errors) { error in
                                errorRow(error)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                }
            }

            Spacer(minLength: 0)

            // Footer with instructions
            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                Text("Drop .nookwidget files into the plugins folder, or double-click to install.")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
    }

    // MARK: - Plugin Row

    @ViewBuilder
    private func pluginRow(_ plugin: PluginLoader.LoadedPlugin) -> some View {
        let meta = plugin.metadata
        let isEnabled = appState.widgetRegistry.isEnabled(plugin.widgetIdentifier)

        HStack(spacing: 12) {
            Image(systemName: meta.systemImage)
                .font(.system(size: 16))
                .foregroundStyle(isEnabled ? Color.accentColor : .secondary)
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isEnabled ? Color.accentColor.opacity(0.1) : .secondary.opacity(0.06))
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(meta.displayName)
                        .font(.system(size: 12, weight: .medium))

                    Text("v\(plugin.manifest.version)")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(
                            RoundedRectangle(cornerRadius: 3)
                                .fill(.quaternary.opacity(0.3))
                        )
                }

                HStack(spacing: 4) {
                    Text("by \(plugin.manifest.author)")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)

                    if let format = plugin.manifest.format {
                        Text("·")
                            .foregroundStyle(.quaternary)
                        Text(format.uppercased())
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            Spacer()

            Button(role: .destructive) {
                appState.pluginManager.uninstall(plugin)
                // Disable from registry if it was enabled
                appState.widgetRegistry.disable(plugin.widgetIdentifier)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)
            .help("Uninstall \(meta.displayName)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
    }

    // MARK: - Error Row

    private func errorRow(_ error: PluginManager.PluginError) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16))
                .foregroundStyle(.yellow)
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(error.fileName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
                Text(error.reason)
                    .font(.system(size: 10))
                    .foregroundStyle(.red.opacity(0.8))
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.red.opacity(0.05))
                .strokeBorder(Color.red.opacity(0.15), lineWidth: 1)
        )
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack {
            Spacer()
            EmptyStateView(
                systemImage: "puzzlepiece.extension",
                title: "No plugins installed",
                subtitle: "Create your own with HTML, CSS, and JavaScript.\nWidgets live in ~/Library/Application Support/NotchKit/Plugins/"
            )
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
