import Foundation

// MARK: - Link Class

/// What a connected USB-C cable has been observed carrying.
///
/// Every case is a **lower bound** on the cable's real capability. macOS reports
/// the link the port actually negotiated, never the rating printed on the cable,
/// so a 40 Gb/s Thunderbolt cable driving a USB 2.0 keyboard negotiates `.usb2`
/// and is indistinguishable from a cheap charge-only cable until something
/// faster is attached to it. The UI reflects this with a `≥` on every rate.
enum CableLinkClass: Sendable {
    /// Nothing plugged into this port.
    case empty
    /// A power contract exists but no data transport came up — typical of
    /// charge-only cables and of Apple's own 240 W USB 2.0 charging cable.
    case powerOnly
    /// USB 2.0 signalling only (480 Mb/s). The USB-C spec allows a compliant
    /// cable to implement nothing faster than this.
    case usb2
    /// SuperSpeed lanes are up — USB 3.2 Gen 1 (5 Gb/s) or Gen 2 (10 Gb/s).
    /// The port controller does not distinguish the two, so the rate is a range.
    case superSpeed
    /// Converged IO tunnelling is active: USB4 / Thunderbolt 3, 4 or 5.
    case thunderbolt

    var title: String {
        switch self {
        case .empty:       "Empty"
        case .powerOnly:   "Power only"
        case .usb2:        "USB 2.0"
        case .superSpeed:  "USB 3.2"
        case .thunderbolt: "Thunderbolt / USB4"
        }
    }

    /// Negotiated data rate. Prefixed with `≥` by the view because the cable
    /// may be capable of far more than the attached device asked for.
    var rate: String {
        switch self {
        case .empty:       ""
        case .powerOnly:   "no data"
        case .usb2:        "480 Mb/s"
        case .superSpeed:  "5–10 Gb/s"
        case .thunderbolt: "40 Gb/s"
        }
    }

    var symbol: String {
        switch self {
        case .empty:       "cable.connector"
        case .powerOnly:   "bolt.fill"
        case .usb2:        "cable.connector"
        case .superSpeed:  "cable.connector.horizontal"
        case .thunderbolt: "bolt.horizontal.fill"
        }
    }

    /// Whether a rate figure is worth showing at all.
    var hasRate: Bool { self != .empty }
}

// MARK: - Power Contract

/// The USB Power Delivery contract currently negotiated on a port.
struct CablePowerContract: Sendable, Equatable {
    /// Watts being delivered under the active contract.
    let watts: Int
    /// Contract voltage in volts.
    let volts: Double
    /// Contract current in amps.
    let amps: Double

    /// Highest current, in milliamps, across every power profile the charger
    /// advertised.
    ///
    /// This is the single best cable-capability signal macOS exposes. USB PD
    /// forbids a source from offering more than 3 A until it has read a 5 A
    /// e-marker from the cable over SOP′ messaging, so an advertised 5000 mA
    /// profile means the charger *verified* the cable's e-marker — it is not an
    /// inference drawn from the wattage.
    let maxOfferedMilliamps: Int

    /// Adapter name, when the charger identifies itself as something more
    /// specific than a generic PD source.
    let adapterName: String?

    var summary: String {
        String(format: "%dW · %.0fV %.1fA", watts, volts, amps)
    }
}

// MARK: - Port Snapshot

/// One physical USB-C port and whatever is plugged into it.
///
/// Field provenance matters here: `isActiveCable`, `isOpticalCable` and
/// `currentLimitMilliamps` originate from the cable's own e-marker chip, which
/// the Mac's PD controller interrogates over SOP′ messaging. They describe the
/// *cable*. `linkClass` and `hasDisplayPort` describe the negotiated *link*, which
/// depends on the device on the far end as much as on the cable.
struct USBCPortInfo: Identifiable, Sendable, Equatable {

    let portNumber: Int
    let isConnected: Bool

    /// Transports the link brought up: `CC`, `USB2`, `USB3`, `CIO`, `DisplayPort`.
    let transportsActive: [String]

    /// E-marker: cable contains active signal conditioning (redriver or retimer).
    /// Passive cables are limited to ~0.8 m at 40 Gb/s; active ones go further.
    let isActiveCable: Bool

    /// E-marker: cable is optical rather than copper. Optical cables carry no
    /// bus power, so they cannot charge.
    let isOpticalCable: Bool

    /// DisplayPort Alt Mode pin assignment is in effect — the cable is carrying video.
    let hasDisplayPort: Bool

    /// Which way round the reversible plug went in (CC1 vs CC2).
    let plugOrientation: Int

    /// Per-port PD current limit in milliamps. Present on some controller
    /// generations and flat zero on others (M2 reports `[0,0,0,0,0]` even while
    /// charging), so it is only ever a fallback behind the charger's advertised
    /// profiles — see `CablePowerContract.maxOfferedMilliamps`.
    let currentLimitMilliamps: Int

    /// Lifetime plug/unplug count for the port. Survives reboots.
    let connectionCount: Int

    /// Power contract, present only on the port actually drawing power.
    let power: CablePowerContract?

    var id: Int { portNumber }

    // MARK: Derived

    /// Classifies the link from the transports the port controller brought up.
    /// Ordered most- to least-capable so the best evidence wins.
    var linkClass: CableLinkClass {
        guard isConnected else { return .empty }
        if transportsActive.contains("CIO") { return .thunderbolt }
        if transportsActive.contains("USB3") { return .superSpeed }
        if transportsActive.contains("USB2") { return .usb2 }
        return .powerOnly
    }

    /// Best available reading of the cable's current rating, in milliamps.
    /// Prefers the charger's advertised profiles over the per-port limit, which
    /// several controller generations leave at zero.
    var cableCurrentMilliamps: Int {
        max(currentLimitMilliamps, power?.maxOfferedMilliamps ?? 0)
    }

    /// Cable current rating in amps, when anything advertised one.
    var ratedAmps: Double? {
        guard isConnected, cableCurrentMilliamps > 0 else { return nil }
        return Double(cableCurrentMilliamps) / 1000
    }

    /// True when the cable is rated above 3 A, which the USB-C spec only permits
    /// for cables carrying an e-marker chip.
    var isEMarked: Bool {
        cableCurrentMilliamps > 3000
    }

    /// Short capability badges for the view.
    var badges: [String] {
        guard isConnected else { return [] }
        var result: [String] = []
        if isActiveCable { result.append("Active") }
        if isOpticalCable { result.append("Optical") }
        if hasDisplayPort { result.append("DisplayPort") }
        if isEMarked { result.append("E-marked") }
        return result
    }
}
