import SwiftUI

/// Tmux Sessions widget -- lists active tmux sessions and lets you
/// attach to them in your preferred terminal emulator.
struct TmuxSessionsWidget: NookWidget {

    let manager: TmuxManager

    var identifier: WidgetIdentifier { .tmuxSessions }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        TmuxView()
            .environment(manager)
    }

    func settingsView() -> some View {
        TmuxSettings()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "terminal")
                .font(.system(size: 7))
                .foregroundStyle(.white.opacity(0.4))
            Text("\(manager.sessions.count)")
                .font(.system(size: 9, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.6))
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
