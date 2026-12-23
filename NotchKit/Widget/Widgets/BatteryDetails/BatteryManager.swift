import Foundation
import IOKit.ps
import Observation

@Observable
final class BatteryManager {

    var percentage: Int = 0
    var isCharging = false
    var cycleCount: Int = 0
    var health: Int = 100
    var timeRemaining: String = ""
    var powerSource: String = ""
    var temperature: Double = 0
    private var refreshTimer: Timer?

    func start() {
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let info = Self.readBatteryInfo()
            DispatchQueue.main.async {
                self?.percentage = info.percentage
                self?.isCharging = info.isCharging
                self?.cycleCount = info.cycleCount
                self?.health = info.health
                self?.timeRemaining = info.timeRemaining
                self?.powerSource = info.powerSource
                self?.temperature = info.temperature
            }
        }
    }

    private struct BatteryInfo {
        var percentage = 0
        var isCharging = false
        var cycleCount = 0
        var health = 100
        var timeRemaining = ""
        var powerSource = "Unknown"
        var temperature = 0.0
    }

    private static func readBatteryInfo() -> BatteryInfo {
        var info = BatteryInfo()

        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              let source = sources.first,
              let desc = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
            return info
        }

        info.percentage = desc[kIOPSCurrentCapacityKey] as? Int ?? 0
        info.isCharging = (desc[kIOPSIsChargingKey] as? Bool) ?? false
        info.powerSource = (desc[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue ? "AC Power" : "Battery"

        if let minutes = desc[kIOPSTimeToEmptyKey] as? Int, minutes > 0 {
            let h = minutes / 60
            let m = minutes % 60
            info.timeRemaining = h > 0 ? "\(h)h \(m)m" : "\(m)m"
        } else if let minutes = desc[kIOPSTimeToFullChargeKey] as? Int, minutes > 0 {
            let h = minutes / 60
            let m = minutes % 60
            info.timeRemaining = h > 0 ? "\(h)h \(m)m to full" : "\(m)m to full"
        }

        // Cycle count and health from IORegistry
        let result = runShell("ioreg -r -c AppleSmartBattery -w0 2>/dev/null", timeout: 3)
        if let match = extractCapture(result.output, pattern: "\"CycleCount\"\\s*=\\s*(\\d+)") {
            info.cycleCount = Int(match) ?? 0
        }
        if let max = extractCapture(result.output, pattern: "\"MaxCapacity\"\\s*=\\s*(\\d+)"),
           let design = extractCapture(result.output, pattern: "\"DesignCapacity\"\\s*=\\s*(\\d+)"),
           let maxInt = Int(max), let designInt = Int(design), designInt > 0 {
            info.health = min(100, (maxInt * 100) / designInt)
        }
        if let temp = extractCapture(result.output, pattern: "\"Temperature\"\\s*=\\s*(\\d+)") {
            info.temperature = (Double(temp) ?? 0) / 100.0
        }

        return info
    }
}
