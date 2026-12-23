import SwiftUI

/// Proxy Tools widget -- dedicated view for network proxy and tunnel Toolbox plugins
/// (wstunnel, naiveproxy, iodine, shadowsocks, v2ray, trojan).
struct ProxyToolsWidget: NookWidget {

    let manager: ToolboxManager

    var identifier: WidgetIdentifier { .proxyTools }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        ProxyView()
            .environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let activeCount = manager.tools(matching: ToolboxManager.proxyToolIDs).filter(\.isActive).count
        if activeCount > 0 {
            HStack(spacing: 3) {
                Image(systemName: "network.badge.shield.half.filled")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.5))
                Text("\(activeCount)")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.green.opacity(0.7))
            }
        }
    }

    func settingsView() -> some View {
        ProxySettings()
            .environment(manager)
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
