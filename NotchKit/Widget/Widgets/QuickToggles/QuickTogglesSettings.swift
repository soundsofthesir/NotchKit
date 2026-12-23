import SwiftUI

struct QuickTogglesSettings: View {

    @Environment(QuickTogglesManager.self) private var manager
    var body: some View {
        Form {
            Section {
                Text("Drag to reorder. Disabled toggles are hidden from the widget.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                // Enabled toggles — reorderable
                List {
                    ForEach(manager.enabledToggles) { item in
                        toggleRow(item, enabled: true)
                    }
                    .onMove { source, destination in
                        manager.move(from: source, to: destination)
                    }
                }
                .frame(minHeight: CGFloat(manager.enabledToggles.count * 34 + 8))
                .listStyle(.plain)
            } header: {
                Label("Visible Toggles", systemImage: "eye")
            }

            // Disabled toggles
            let disabled = disabledToggles
            if !disabled.isEmpty {
                Section {
                    ForEach(disabled) { item in
                        toggleRow(item, enabled: false)
                    }
                } header: {
                    Label("Hidden Toggles", systemImage: "eye.slash")
                }
            }

            Section("About") {
                ForEach(QuickToggleID.allCases) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Label(item.label, systemImage: item.icon)
                            .font(.callout.weight(.medium))
                        Text(item.description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Helpers

    private var disabledToggles: [QuickToggleID] {
        QuickToggleID.allCases.filter { !manager.isEnabled($0) }
    }

    @ViewBuilder
    private func toggleRow(_ item: QuickToggleID, enabled: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: item.icon)
                .font(.system(size: 12))
                .foregroundStyle(enabled ? .primary : .secondary)
                .frame(width: 20)

            Text(item.label)
                .font(.system(size: 12))
                .foregroundStyle(enabled ? .primary : .secondary)

            Spacer()

            Button {
                withAnimation {
                    manager.setEnabled(item, enabled: !enabled)
                }
            } label: {
                Image(systemName: enabled ? "minus.circle.fill" : "plus.circle.fill")
                    .foregroundStyle(enabled ? .red.opacity(0.7) : .green.opacity(0.7))
                    .font(.system(size: 14))
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
    }
}
