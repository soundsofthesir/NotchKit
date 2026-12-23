import SwiftUI

struct GitStatusWidget: NookWidget {

    let manager: GitManager

    var identifier: WidgetIdentifier { .gitStatus }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        GitView()
            .environment(manager)
    }

    func settingsView() -> some View {
        GitSettings()
            .environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let s = manager.status
        if s.isRepo {
            HStack(spacing: 3) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.4))
                Text(s.branch.prefix(10))
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
                if s.modified + s.staged + s.untracked > 0 {
                    Text("\(s.modified + s.staged + s.untracked)")
                        .font(.system(size: 8, weight: .medium).monospacedDigit())
                        .foregroundStyle(.yellow.opacity(0.7))
                }
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
