import Foundation
import IOKit.ps
import Observation
import os

/// Monitors battery state and power source changes.
@Observable
final class PowerMonitor {

    var batteryLevel: Int = -1        // 0-100, or -1 if no battery
    var isCharging: Bool = false
    var isOnBattery: Bool = false
    var hasBattery: Bool = false

    private var timer: Timer?

    // MARK: - Lifecycle

    func start() {
        readBatteryState()
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.readBatteryState()
        }
        Logger.app.info("PowerMonitor started (battery: \(self.batteryLevel)%)")
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Read

    private func readBatteryState() {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [Any],
              let firstSource = sources.first else {
            hasBattery = false
            return
        }

        guard let info = IOPSGetPowerSourceDescription(snapshot, firstSource as CFTypeRef)?.takeUnretainedValue() as? [String: Any] else {
            hasBattery = false
            return
        }

        hasBattery = true
        batteryLevel = info[kIOPSCurrentCapacityKey] as? Int ?? -1
        isCharging = (info[kIOPSIsChargingKey] as? Bool) ?? false
        let source = info[kIOPSPowerSourceStateKey] as? String ?? ""
        isOnBattery = (source == kIOPSBatteryPowerValue)
    }

    // MARK: - Display

    var batteryIcon: String {
        if isCharging { return "battery.100.bolt" }
        switch batteryLevel {
        case 0..<10: return "battery.0"
        case 10..<25: return "battery.25"
        case 25..<50: return "battery.50"
        case 50..<75: return "battery.75"
        default: return "battery.100"
        }
    }
}
