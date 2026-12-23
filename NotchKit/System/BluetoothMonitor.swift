import CoreBluetooth
import Observation
import os

/// Monitors connected Bluetooth devices via CoreBluetooth.
@Observable
final class BluetoothMonitor: NSObject, CBCentralManagerDelegate {

    struct BTDevice: Identifiable, Equatable {
        let id: UUID
        let name: String
        let rssi: Int

        var signalIcon: String {
            switch rssi {
            case -50...0: "wifi.circle.fill"
            case -70..<(-50): "wifi.circle"
            default: "wifi.exclamationmark.circle"
            }
        }
    }

    var isAvailable: Bool = false
    var connectedDevices: [BTDevice] = []

    private var centralManager: CBCentralManager?

    // MARK: - Lifecycle

    func start() {
        centralManager = CBCentralManager(delegate: self, queue: .main, options: [
            CBCentralManagerOptionShowPowerAlertKey: false
        ])
    }

    func stop() {
        centralManager?.stopScan()
        centralManager = nil
    }

    // MARK: - CBCentralManagerDelegate

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        isAvailable = central.state == .poweredOn
        if isAvailable {
            Logger.app.info("Bluetooth available")
        } else {
            connectedDevices = []
            Logger.app.info("Bluetooth unavailable (state: \(central.state.rawValue))")
        }
    }
}
