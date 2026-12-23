import SwiftUI

/// Grid of app icons for quick launching.
struct QuickAppsView: View {

    @Environment(QuickAppsManager.self) private var manager

    private let columns = [
        GridItem(.adaptive(minimum: 48, maximum: 56), spacing: 8)
    ]

    var body: some View {
        if manager.apps.isEmpty {
            emptyState
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(manager.apps) { app in
                        appButton(app)
                    }
                }
                .padding(10)
            }
        }
    }

    @ViewBuilder
    private func appButton(_ app: QuickAppsManager.AppInfo) -> some View {
        Button(action: { manager.launch(bundleID: app.bundleID) }) {
            VStack(spacing: 4) {
                Image(nsImage: app.icon)
                    .resizable()
                    .frame(width: 32, height: 32)
                Text(app.name)
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                    .frame(width: 48)
            }
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "square.grid.2x2")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text("No apps configured")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
