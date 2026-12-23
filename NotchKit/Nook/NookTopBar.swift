import SwiftUI

/// Top bar of the nook dashboard. Shows widget icons, settings gear, lock, and close.
struct NookTopBar: View {

    @Environment(NotchViewModel.self) private var viewModel
    @Environment(WidgetRegistry.self) private var registry

    var body: some View {
        HStack(spacing: 8) {
            // Widget indicator icons
            HStack(spacing: 4) {
                ForEach(registry.enabledWidgets) { widget in
                    let meta = registry.metadata(for: widget.identifier)
                    Image(systemName: meta?.systemImage ?? "puzzlepiece.extension")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(meta?.displayName ?? widget.identifier.rawValue)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Active widgets: \(registry.enabledWidgets.map { registry.metadata(for: $0.identifier)?.displayName ?? $0.identifier.rawValue }.joined(separator: ", "))")

            Spacer()

            Button(action: openSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")

            Button(action: { viewModel.toggleLock() }) {
                Image(systemName: viewModel.isLocked ? "lock.fill" : "lock.open")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(viewModel.isLocked ? .white : .secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(viewModel.isLocked ? "Unlock nook" : "Lock nook open")

            Button(action: { viewModel.close() }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close nook")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private func openSettings() {
        viewModel.close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            NotificationCenter.default.post(name: .openSettings, object: nil)
        }
    }
}
