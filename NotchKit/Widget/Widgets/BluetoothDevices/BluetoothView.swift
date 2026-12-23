import SwiftUI

struct BluetoothView: View {

    @Environment(BluetoothMonitor.self) private var monitor

    var body: some View {
        if monitor.connectedDevices.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "wave.3.right")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.3))
                Text("No devices connected")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(monitor.connectedDevices) { device in
                        HStack(spacing: 8) {
                            Image(systemName: device.signalIcon)
                                .font(.system(size: 10))
                                .foregroundStyle(.blue.opacity(0.6))

                            Text(device.name)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.white.opacity(0.9))
                                .lineLimit(1)

                            Spacer()

                            Text("Connected")
                                .font(.system(size: 8))
                                .foregroundStyle(.green.opacity(0.5))
                        }
                        .widgetCard()
                    }
                }
                .padding(6)
            }
        }
    }
}
