import SwiftUI

struct BatteryView: View {

    @Environment(BatteryManager.self) private var manager

    var body: some View {
        VStack(spacing: 4) {
            // Big percentage
            HStack(spacing: 4) {
                Image(systemName: batteryIcon)
                    .font(.system(size: 14))
                    .foregroundStyle(batteryColor)
                Text("\(manager.percentage)%")
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.9))
            }

            // Details
            infoRow("Health", value: "\(manager.health)%", icon: "heart")
            infoRow("Cycles", value: "\(manager.cycleCount)", icon: "arrow.clockwise")
            infoRow("Source", value: manager.powerSource, icon: manager.isCharging ? "bolt.fill" : "battery.100percent")

            if !manager.timeRemaining.isEmpty {
                infoRow("Time", value: manager.timeRemaining, icon: "clock")
            }

            if manager.temperature > 0 {
                infoRow("Temp", value: String(format: "%.1f\u{00B0}C", manager.temperature), icon: "thermometer.medium")
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func infoRow(_ label: String, value: String, icon: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 7))
                .foregroundStyle(.white.opacity(0.3))
                .frame(width: 12)
            Text(label)
                .font(.system(size: 8))
                .foregroundStyle(.white.opacity(0.4))
            Spacer()
            Text(value)
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(.white.opacity(0.7))
        }
        .padding(.horizontal, 4)
    }

    private var batteryIcon: String {
        if manager.isCharging { return "battery.100percent.bolt" }
        if manager.percentage > 75 { return "battery.100percent" }
        if manager.percentage > 50 { return "battery.75percent" }
        if manager.percentage > 25 { return "battery.50percent" }
        return "battery.25percent"
    }

    private var batteryColor: Color {
        if manager.isCharging { return .green }
        if manager.percentage > 20 { return .white }
        return .red
    }
}
