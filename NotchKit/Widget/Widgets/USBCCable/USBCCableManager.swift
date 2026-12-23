import Foundation
import IOKit
import Observation
import os

/// Reads USB-C port and cable state straight out of the IORegistry.
///
/// Apple Silicon Macs expose one `IOAccessoryManager` subclass per physical port
/// (`Port-USB-C@1`, `Port-MagSafe 3@1`, …), published by the `AppleHPM` driver that
/// owns the Type-C power-delivery controller. That controller interrogates the
/// cable's e-marker chip over SOP′ PD messaging at plug-in, so properties like
/// `ActiveCable`, `OpticalCable` and the PD current limits are read from the cable
/// itself rather than inferred.
///
/// Everything here goes through IOKit directly instead of shelling out to `ioreg`
/// and regexing the output: no process spawn per refresh, and the values arrive
/// already typed.
@Observable
final class USBCCableManager {

    private(set) var ports: [USBCPortInfo] = []
    private(set) var isSupported = true

    private var refreshTimer: Timer?

    /// Ports with something plugged in, which is what the live activity summarises.
    var connectedPorts: [USBCPortInfo] {
        ports.filter(\.isConnected)
    }

    /// The most capable cable currently attached, for compact summaries.
    var headlinePort: USBCPortInfo? {
        connectedPorts.max { lhs, rhs in
            rank(lhs.linkClass) < rank(rhs.linkClass)
        }
    }

    private func rank(_ linkClass: CableLinkClass) -> Int {
        switch linkClass {
        case .empty:       0
        case .powerOnly:   1
        case .usb2:        2
        case .superSpeed:  3
        case .thunderbolt: 4
        }
    }

    // MARK: - Lifecycle

    func start() {
        refresh()
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let snapshot = Self.readPorts()
            DispatchQueue.main.async {
                guard let self else { return }
                // IOKit returns the same values every tick while nothing changes;
                // skipping identical writes avoids waking SwiftUI 30 times a minute.
                if self.ports != snapshot {
                    self.ports = snapshot
                }
                self.isSupported = !snapshot.isEmpty
            }
        }
    }

    // MARK: - IORegistry Reads

    /// Matches the `IOAccessoryManager` *base* class rather than a concrete driver
    /// such as `AppleTCControllerType10`. IOKit's provider-class matching walks the
    /// class hierarchy, so this picks up every port-controller generation instead of
    /// binding the widget to one Mac model. MagSafe ports match too and are filtered
    /// out on `PortTypeDescription`.
    private static func readPorts() -> [USBCPortInfo] {
        guard let matching = IOServiceMatching("IOAccessoryManager") else { return [] }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            Logger.widget.error("USB-C: IOServiceGetMatchingServices failed")
            return []
        }
        defer { IOObjectRelease(iterator) }

        // The charger identifies itself once, globally, with no reference to which
        // port it arrived on — so read it once here and attribute it below to the
        // port that `isPowerInActive` fingers as the one carrying it.
        let adapter = readAdapterContract()
        var result: [USBCPortInfo] = []

        while case let entry = IOIteratorNext(iterator), entry != IO_OBJECT_NULL {
            defer { IOObjectRelease(entry) }

            guard let props = properties(of: entry),
                  (props["PortTypeDescription"] as? String) == "USB-C" else { continue }

            let transports = (props["TransportsActive"] as? [String]) ?? []
            let superSpeed = flag(props, "IOAccessoryUSBSuperSpeedActive")
            let isDrawingPower = isPowerInActive(entry)

            // "Connected" has several independent witnesses because a charge-only
            // cable raises none of the data-side flags, and a bus-powered accessory
            // raises none of the power-side ones.
            let isConnected = flag(props, "ConnectionActive")
                || flag(props, "IOAccessoryDetect")
                || isDrawingPower
                || !transports.filter { $0 != "CC" }.isEmpty

            // Some controllers report SuperSpeed on the dedicated flag without
            // listing USB3 in TransportsActive. Fold it in so the classifier sees it.
            var effectiveTransports = transports
            if superSpeed, !effectiveTransports.contains("USB3") {
                effectiveTransports.append("USB3")
            }

            let limits = (props["IOAccessoryPowerCurrentLimits"] as? [NSNumber])?.map(\.intValue) ?? []

            result.append(USBCPortInfo(
                portNumber: (props["PortNumber"] as? Int) ?? result.count + 1,
                isConnected: isConnected,
                transportsActive: effectiveTransports,
                isActiveCable: flag(props, "ActiveCable"),
                isOpticalCable: flag(props, "OpticalCable"),
                hasDisplayPort: flag(props, "DisplayPortPinAssignment")
                    || effectiveTransports.contains("DisplayPort"),
                plugOrientation: (props["PlugOrientation"] as? Int) ?? 0,
                currentLimitMilliamps: limits.max() ?? 0,
                connectionCount: (props["ConnectionCount"] as? Int) ?? 0,
                power: isDrawingPower ? adapter : nil
            ))
        }

        return result.sorted { $0.portNumber < $1.portNumber }
    }

    /// Decides whether a port is the one carrying the charger.
    ///
    /// The obvious signal — `Power In` reporting `Active = true` — turns out to be
    /// unreliable: on Apple Silicon it reads `false` on every port even with a live
    /// 100 W contract. What does distinguish the charging port is that its `Power In`
    /// node gains child features (`USB-PD`, `Brick ID`, `TypeC`) once a charger
    /// negotiates, while idle ports have none. Both signals are accepted so the
    /// check still works on hardware where `Active` behaves as documented.
    private static func isPowerInActive(_ entry: io_registry_entry_t) -> Bool {
        var iterator: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(entry, kIOServicePlane, &iterator) == KERN_SUCCESS else {
            return false
        }
        defer { IOObjectRelease(iterator) }

        while case let child = IOIteratorNext(iterator), child != IO_OBJECT_NULL {
            defer { IOObjectRelease(child) }
            guard let props = properties(of: child),
                  (props["FeatureTypeDescription"] as? String) == "Power In" else { continue }
            if flag(props, "Active") || hasChildren(child) { return true }
        }
        return false
    }

    private static func hasChildren(_ entry: io_registry_entry_t) -> Bool {
        var iterator: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(entry, kIOServicePlane, &iterator) == KERN_SUCCESS else {
            return false
        }
        defer { IOObjectRelease(iterator) }

        let child = IOIteratorNext(iterator)
        guard child != IO_OBJECT_NULL else { return false }
        IOObjectRelease(child)
        return true
    }

    /// Reads the live PD contract from the battery controller's `AdapterDetails`.
    /// When nothing is charging the dictionary collapses to `{"FamilyCode" = 0}`,
    /// with no wattage — that is the signal that there is no contract, not an error.
    private static func readAdapterContract() -> CablePowerContract? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }

        guard let props = properties(of: service),
              let details = props["AdapterDetails"] as? [String: Any],
              let watts = details["Watts"] as? Int, watts > 0 else { return nil }

        // Voltage lives under `AdapterVoltage`, in millivolts. The plain `Voltage`
        // key on this service is the *battery* voltage and must not be used here.
        let millivolts = (details["AdapterVoltage"] as? Int) ?? 0
        let milliamps = (details["Current"] as? Int) ?? 0

        // Walk every advertised power profile for the highest current on offer.
        let menu = (details["UsbHvcMenu"] as? [[String: Any]]) ?? []
        let maxOffered = menu.compactMap { $0["MaxCurrent"] as? Int }.max() ?? milliamps

        return CablePowerContract(
            watts: watts,
            volts: Double(millivolts) / 1000,
            amps: Double(milliamps) / 1000,
            maxOfferedMilliamps: maxOffered,
            adapterName: adapterName(from: details)
        )
    }

    /// Most PD chargers self-describe as the generic `"pd charger"`, which is not
    /// worth a row in a widget this small. Only genuinely identifying names pass.
    private static func adapterName(from details: [String: Any]) -> String? {
        let raw = (details["Name"] as? String) ?? (details["Description"] as? String) ?? ""
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.caseInsensitiveCompare("pd charger") != .orderedSame else {
            return nil
        }
        return trimmed
    }

    // MARK: - Property Helpers

    private static func properties(of entry: io_registry_entry_t) -> [String: Any]? {
        var unmanaged: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(entry, &unmanaged, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = unmanaged?.takeRetainedValue() as? [String: Any] else { return nil }
        return dict
    }

    /// IOKit booleans arrive as `CFBoolean` on some keys and as a 0/1 `CFNumber` on
    /// others, and which one you get varies by controller generation.
    private static func flag(_ props: [String: Any], _ key: String) -> Bool {
        if let value = props[key] as? Bool { return value }
        if let number = props[key] as? NSNumber { return number.intValue != 0 }
        return false
    }
}
