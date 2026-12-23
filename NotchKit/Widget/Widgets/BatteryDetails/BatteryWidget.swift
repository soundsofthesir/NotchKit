import SwiftUI

struct BatteryDetailsWidget: NookWidget {

    let manager: BatteryManager

    var identifier: WidgetIdentifier { .batteryDetails }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        BatteryView().environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        HStack(spacing: 3) {
            Image(systemName: manager.isCharging ? "bolt.fill" : "battery.100percent")
                .font(.system(size: 7))
                .foregroundStyle(manager.isCharging ? .green.opacity(0.7) : .white.opacity(0.4))
            Text("\(manager.percentage)%")
                .font(.system(size: 9, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.6))
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
