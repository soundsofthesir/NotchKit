import SwiftUI

/// Hotspot widget — native auto-hotspot daemon management.
/// Shows SSID, connection status, and daemon toggle.
struct HotspotWidget: NookWidget {

    let manager: HotspotManager

    var identifier: WidgetIdentifier { .hotspot }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        HotspotView()
            .environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        if manager.isActive {
            HStack(spacing: 3) {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.5))
                if !manager.detectedSSID.isEmpty {
                    Text(manager.detectedSSID)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.green.opacity(0.7))
                        .lineLimit(1)
                }
            }
        }
    }

    func settingsView() -> some View {
        HotspotSettings()
            .environment(manager)
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
