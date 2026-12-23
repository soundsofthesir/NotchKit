import SwiftUI

/// Grid of shortcut buttons for one-click execution.
struct ShortcutsView: View {

    @Environment(ShortcutsManager.self) private var manager

    private let columns = [
        GridItem(.adaptive(minimum: 70, maximum: 90), spacing: 6)
    ]

    var body: some View {
        if manager.selectedShortcuts.isEmpty {
            emptyState
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(manager.selectedShortcuts, id: \.self) { name in
                        shortcutButton(name: name)
                    }
                }
                .padding(8)
            }
        }
    }

    @ViewBuilder
    private func shortcutButton(name: String) -> some View {
        let isRunning = manager.isRunning == name

        Button(action: { manager.runShortcut(name: name) }) {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(.white.opacity(0.08))
                        .frame(width: 36, height: 36)

                    if isRunning {
                        ProgressView()
                            .scaleEffect(0.5)
                    } else {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }

                Text(name)
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(width: 70)
            }
        }
        .buttonStyle(.plain)
        .disabled(isRunning)
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "command.square")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text("No shortcuts selected")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
            Text("Add shortcuts in Settings")
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.25))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
