import SwiftUI

/// Bluetooth widget — shows paired devices from the existing BluetoothMonitor.
/// Uses the BluetoothMonitor already created in AppState.
struct BluetoothDevicesWidget: NookWidget {

    let monitor: BluetoothMonitor

    var identifier: WidgetIdentifier { .bluetoothDevices }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        BluetoothView().environment(monitor)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let count = monitor.connectedDevices.count
        if count > 0 {
            HStack(spacing: 3) {
                Image(systemName: "wave.3.right")
                    .font(.system(size: 7))
                    .foregroundStyle(.blue.opacity(0.6))
                Text("\(count)")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    func onActivate() { monitor.start() }
    func onDeactivate() { monitor.stop() }
}
