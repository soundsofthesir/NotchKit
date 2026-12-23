import SwiftUI

// MARK: - Per-Tool Config Section (Shared)

/// Renders a settings section for a single Toolbox tool's configurable fields.
/// Used by ProxyTools and Hotspot settings.
struct ToolConfigSection: View {

    @Bindable var tool: ToolRuntime
    let fields: [ToolConfigField]

    /// Local draft of config values — only written to disk on Save.
    @State private var draft: [String: String] = [:]
    @State private var revealedSecrets: Set<String> = []

    var body: some View {
        Section {
            // Status badge
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 6, height: 6)
                Text(statusLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Config fields
            ForEach(fields) { field in
                configFieldView(field)
            }

            // onSave description
            if let onSave = tool.manifest.onSave, let desc = onSave.description {
                Text(desc)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Save button
            HStack {
                Spacer()
                Button {
                    tool.configValues = draft
                    tool.saveConfig()
                } label: {
                    if tool.isSaving {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 50)
                    } else {
                        Text(hasChanges ? "Save" : "Saved")
                            .frame(width: 50)
                    }
                }
                .disabled(!hasChanges || tool.isSaving)
            }

            // History & restore (tunnel/proxy tools only)
            historySection
        } header: {
            Label {
                Text(tool.manifest.name)
            } icon: {
                Image(systemName: tool.manifest.icon)
            }
        }
        .onAppear { draft = tool.configValues }
    }

    // MARK: - History

    @ViewBuilder
    private var historySection: some View {
        if tool.hasHistory {
            DisclosureGroup("Config History (\(tool.configHistory.count))") {
                ForEach(tool.configHistory) { snapshot in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(snapshot.date, style: .date)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                            Text(snapshot.date, style: .time)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.tertiary)
                            Text(snapshotSummary(snapshot))
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(.tertiary)
                                .lineLimit(2)
                        }

                        Spacer()

                        Button("Restore") {
                            draft = snapshot.values
                        }
                        .font(.system(size: 10))
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button {
                            tool.deleteSnapshot(snapshot)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 9))
                                .foregroundStyle(.red.opacity(0.6))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 2)
                }

                if tool.configHistory.count > 1 {
                    Button("Clear All History", role: .destructive) {
                        tool.clearHistory()
                    }
                    .font(.caption)
                }
            }
            .font(.caption)
        }
    }

    private func snapshotSummary(_ snapshot: ConfigSnapshot) -> String {
        let secretKeys = Set(fields.filter { $0.type == "secret" }.map(\.key))
        return snapshot.values
            .filter { !secretKeys.contains($0.key) }
            .sorted(by: { $0.key < $1.key })
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
    }

    // MARK: - Field Rendering

    @ViewBuilder
    private func configFieldView(_ field: ToolConfigField) -> some View {
        let binding = Binding<String>(
            get: { draft[field.key] ?? field.defaultValue ?? "" },
            set: { draft[field.key] = $0 }
        )

        switch field.type {
        case "bool":
            Toggle(field.label, isOn: Binding(
                get: { (draft[field.key] ?? field.defaultValue ?? "false") == "true" },
                set: { draft[field.key] = $0 ? "true" : "false" }
            ))
            if let desc = field.description {
                Text(desc).font(.caption).foregroundStyle(.secondary)
            }

        case "secret":
            VStack(alignment: .leading, spacing: 4) {
                Text(field.label)
                    .font(.callout)
                HStack(spacing: 4) {
                    if revealedSecrets.contains(field.key) {
                        TextField(field.placeholder ?? "", text: binding)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                    } else {
                        SecureField(field.placeholder ?? "", text: binding)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                    }
                    Button {
                        if revealedSecrets.contains(field.key) {
                            revealedSecrets.remove(field.key)
                        } else {
                            revealedSecrets.insert(field.key)
                        }
                    } label: {
                        Image(systemName: revealedSecrets.contains(field.key) ? "eye.slash" : "eye")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                if let desc = field.description {
                    Text(desc).font(.caption).foregroundStyle(.secondary)
                }
            }

        case "int":
            HStack {
                Text(field.label)
                Spacer()
                TextField(field.placeholder ?? "0", text: binding)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11, design: .monospaced))
                    .frame(width: 80)
                    .multilineTextAlignment(.trailing)
            }
            if let desc = field.description {
                Text(desc).font(.caption).foregroundStyle(.secondary)
            }

        default: // "string"
            VStack(alignment: .leading, spacing: 4) {
                Text(field.label)
                    .font(.callout)
                TextField(field.placeholder ?? "", text: binding)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11, design: .monospaced))
                if let desc = field.description {
                    Text(desc).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Helpers

    private var hasChanges: Bool {
        draft != tool.configValues
    }

    private var statusColor: Color {
        if !tool.isInstalled { return .red }
        return tool.isActive ? .green : .secondary
    }

    private var statusLabel: String {
        if !tool.isInstalled { return "Not installed" }
        return tool.isActive ? "Active" : "Inactive"
    }
}
