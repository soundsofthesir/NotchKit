import SwiftUI

struct NetworkDebugWidget: NookWidget {

    let manager: NetworkDebugManager

    var identifier: WidgetIdentifier { .networkDebug }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        NetworkDebugView().environment(manager)
    }

    func settingsView() -> some View {
        NetworkDebugSettings()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        if let ms = manager.latencyMs {
            HStack(spacing: 3) {
                Image(systemName: "bolt")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.4))
                Text(String(format: "%.0fms", ms))
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(ms < 50 ? .green.opacity(0.7) : ms < 150 ? .yellow.opacity(0.7) : .red.opacity(0.7))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
