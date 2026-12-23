import SwiftUI

/// Tailscale widget -- dedicated view for the Tailscale VPN Toolbox plugin.
struct TailscaleWidget: NookWidget {

    let manager: ToolboxManager

    var identifier: WidgetIdentifier { .tailscale }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        TailscaleView()
            .environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let tools = manager.tools(matching: ToolboxManager.tailscaleToolIDs)
        let isActive = tools.contains(where: \.isActive)
        if isActive {
            HStack(spacing: 3) {
                Image(systemName: "network")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.5))
                Text("TS")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.green.opacity(0.7))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
