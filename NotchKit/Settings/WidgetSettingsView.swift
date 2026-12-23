import SwiftUI

/// Widget settings tab: sidebar list with toggles + detail pane for per-widget settings.
struct WidgetSettingsView: View {

    @Environment(WidgetRegistry.self) private var registry
    @State private var selectedWidget: WidgetIdentifier?
    @State private var searchText = ""

    var body: some View {
        HStack(spacing: 0) {
            widgetSidebar
            Divider()
            detailPane
        }
    }

    // MARK: - Sidebar

    private var widgetSidebar: some View {
        VStack(spacing: 0) {
            // Search field
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                TextField("Search widgets", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .padding(8)

            Divider()

            ScrollView {
                VStack(spacing: 2) {
                    let enabledIds = registry.enabledOrder.filter { matchesSearch($0) }
                    let disabledIds = registry.allIdentifiers.filter { !registry.isEnabled($0) && matchesSearch($0) }

                    // Enabled widgets in display order (flat, user-ordered)
                    ForEach(enabledIds, id: \.self) { widgetId in
                        sidebarRow(widgetId, isEnabled: true)
                    }

                    // Disabled widgets grouped by category
                    if !disabledIds.isEmpty {
                        ForEach(WidgetCategory.allCases) { category in
                            let categoryWidgets = disabledIds.filter { registry.metadata(for: $0)?.category == category }
                            if !categoryWidgets.isEmpty {
                                categoryHeader(category)
                                    .padding(.top, category == WidgetCategory.allCases.first ? 6 : 10)
                                    .padding(.bottom, 2)

                                ForEach(categoryWidgets, id: \.self) { widgetId in
                                    sidebarRow(widgetId, isEnabled: false)
                                }
                            }
                        }
                    }
                }
                .padding(8)
            }
        }
        .frame(width: 200)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func matchesSearch(_ id: WidgetIdentifier) -> Bool {
        guard !searchText.isEmpty else { return true }
        let name = registry.metadata(for: id)?.displayName ?? id.rawValue
        return name.localizedCaseInsensitiveContains(searchText)
    }

    private func categoryHeader(_ category: WidgetCategory) -> some View {
        HStack(spacing: 5) {
            line
            HStack(spacing: 3) {
                Image(systemName: category.systemImage)
                    .font(.system(size: 8))
                Text(category.displayName)
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(.quaternary)
            .fixedSize()
            line
        }
        .padding(.horizontal, 4)
    }

    @ViewBuilder
    private func sidebarRow(_ id: WidgetIdentifier, isEnabled: Bool) -> some View {
        let isSelected = selectedWidget == id
        let meta = registry.metadata(for: id)

        HStack(spacing: 8) {
            // Clickable label area — selects the widget in the detail pane
            Button {
                selectedWidget = id
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: meta?.systemImage ?? "puzzlepiece.extension")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(isEnabled ? Color.accentColor : .secondary)
                        .frame(width: 22, height: 22)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isEnabled ? Color.accentColor.opacity(0.1) : .secondary.opacity(0.06))
                        )

                    Text(meta?.displayName ?? id.rawValue)
                        .font(.system(size: 12))
                        .foregroundStyle(isEnabled ? .primary : .secondary)
                        .lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            Toggle("", isOn: enabledBinding(for: id))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.12) : .clear)
        )
    }

    private var line: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor).opacity(0.4))
            .frame(height: 0.5)
    }

    // MARK: - Detail Pane

    private var detailPane: some View {
        Group {
            if let id = selectedWidget {
                widgetDetail(id)
            } else {
                emptyDetail
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func widgetDetail(_ id: WidgetIdentifier) -> some View {
        let isEnabled = registry.isEnabled(id)
        let meta = registry.metadata(for: id)

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Widget header
                HStack(spacing: 12) {
                    Image(systemName: meta?.systemImage ?? "puzzlepiece.extension")
                        .font(.system(size: 20))
                        .foregroundStyle(isEnabled ? Color.accentColor : .secondary)
                        .frame(width: 36, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isEnabled ? Color.accentColor.opacity(0.1) : .secondary.opacity(0.06))
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(meta?.displayName ?? id.rawValue)
                            .font(.headline)
                        Text("\(meta?.sizeLabel ?? "Medium") widget")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: enabledBinding(for: id))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .labelsHidden()
                }

                Divider()

                // Settings content or placeholder
                if isEnabled {
                    if meta?.hasSettings == true, let entry = registry.registered[id] {
                        entry.widget.settingsView()
                    } else {
                        Text("No additional settings for this widget.")
                            .font(.callout)
                            .foregroundStyle(.tertiary)
                    }
                } else {
                    Label("Enable this widget to configure it.", systemImage: "power")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Shared Toggle Binding

    private func enabledBinding(for id: WidgetIdentifier) -> Binding<Bool> {
        Binding(
            get: { registry.isEnabled(id) },
            set: { enabled in
                selectedWidget = id
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    if enabled { registry.enable(id) } else { registry.disable(id) }
                }
            }
        )
    }

    private var emptyDetail: some View {
        EmptyStateView(
            systemImage: "square.grid.2x2",
            title: "Select a widget",
            subtitle: "\u{2318}-drag in the nook to reorder"
        )
    }
}
