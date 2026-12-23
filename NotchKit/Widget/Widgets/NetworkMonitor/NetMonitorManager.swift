import Foundation
import Observation
import os

/// Monitors network bandwidth by polling netstat byte counters.
@Observable
final class NetMonitorManager {

    struct NetInterface: Identifiable, Equatable {
        let name: String
        var displayName: String { Self.friendlyName(name) }
        var bytesIn: UInt64 = 0
        var bytesOut: UInt64 = 0
        var speedIn: Double = 0   // bytes/sec
        var speedOut: Double = 0  // bytes/sec
        var id: String { name }

        static func friendlyName(_ name: String) -> String {
            if name.hasPrefix("en0") { return "WiFi" }
            if name.hasPrefix("en") { return "Ethernet" }
            if name.hasPrefix("utun") { return "VPN" }
            if name.hasPrefix("lo") { return "Loopback" }
            if name.hasPrefix("bridge") { return "Bridge" }
            return name
        }
    }

    var interfaces: [NetInterface] = []
    var downloadHistory: [Double] = []
    var uploadHistory: [Double] = []
    var isLoading = true

    var totalDownSpeed: Double { interfaces.reduce(0) { $0 + $1.speedIn } }
    var totalUpSpeed: Double { interfaces.reduce(0) { $0 + $1.speedOut } }

    private var refreshTimer: Timer?
    private var lastSample: [String: (bytesIn: UInt64, bytesOut: UInt64)] = [:]
    private var lastSampleTime: Date?
    private static let maxHistory = 30

    func start() {
        // Take initial sample
        lastSample = sampleInterfaces()
        lastSampleTime = Date()
        isLoading = false

        let interval = UserDefaults.standard.object(forKey: "netMonitorInterval") != nil
            ? Double(UserDefaults.standard.integer(forKey: "netMonitorInterval")) : 2
        refreshTimer = Timer.scheduledTimer(withTimeInterval: max(1, interval), repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    private func refresh() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let now = Date()
            let current = self.sampleInterfaces()
            let elapsed = self.lastSampleTime.map { now.timeIntervalSince($0) } ?? 2

            var updated: [NetInterface] = []
            for (name, counters) in current {
                let prev = self.lastSample[name]
                let deltaIn = prev.map { counters.bytesIn > $0.bytesIn ? counters.bytesIn - $0.bytesIn : 0 } ?? 0
                let deltaOut = prev.map { counters.bytesOut > $0.bytesOut ? counters.bytesOut - $0.bytesOut : 0 } ?? 0

                var iface = NetInterface(name: name)
                iface.bytesIn = counters.bytesIn
                iface.bytesOut = counters.bytesOut
                iface.speedIn = Double(deltaIn) / elapsed
                iface.speedOut = Double(deltaOut) / elapsed
                updated.append(iface)
            }

            // Sort: WiFi first, then VPN, then others
            updated.sort { a, b in
                let order = ["en0": 0, "en1": 1]
                let oa = a.name.hasPrefix("utun") ? 2 : (order[a.name] ?? 3)
                let ob = b.name.hasPrefix("utun") ? 2 : (order[b.name] ?? 3)
                return oa < ob
            }

            // Filter to interfaces with any traffic
            let active = updated.filter { $0.bytesIn > 0 || $0.bytesOut > 0 }
            let totalDown = active.reduce(0) { $0 + $1.speedIn }
            let totalUp = active.reduce(0) { $0 + $1.speedOut }

            self.lastSample = current
            self.lastSampleTime = now

            DispatchQueue.main.async {
                self.interfaces = active
                self.downloadHistory.append(totalDown)
                self.uploadHistory.append(totalUp)
                if self.downloadHistory.count > Self.maxHistory {
                    self.downloadHistory.removeFirst()
                    self.uploadHistory.removeFirst()
                }
                self.isLoading = false
            }
        }
    }

    /// Read byte counters from netstat for all interfaces.
    private func sampleInterfaces() -> [String: (bytesIn: UInt64, bytesOut: UInt64)] {
        let result = runShell("netstat -I '' -b 2>/dev/null | tail -n +2", timeout: 3)
        var samples: [String: (UInt64, UInt64)] = [:]

        for line in result.output.split(separator: "\n") {
            let cols = line.split(whereSeparator: \.isWhitespace)
            // Format: Name Mtu Network Address Ipkts Ierrs Ibytes Opkts Oerrs Obytes Coll
            guard cols.count >= 10,
                  let bytesIn = UInt64(cols[6]),
                  let bytesOut = UInt64(cols[9]) else { continue }

            let name = String(cols[0])
            // Skip loopback and link-local duplicates (keep first occurrence per interface)
            guard !name.hasPrefix("lo"), samples[name] == nil else { continue }
            samples[name] = (bytesIn, bytesOut)
        }

        return samples
    }

    /// Format bytes/sec as human-readable string.
    static func formatSpeed(_ bytesPerSec: Double) -> String {
        if bytesPerSec < 1024 { return String(format: "%.0f B/s", bytesPerSec) }
        if bytesPerSec < 1024 * 1024 { return String(format: "%.1f KB/s", bytesPerSec / 1024) }
        if bytesPerSec < 1024 * 1024 * 1024 { return String(format: "%.1f MB/s", bytesPerSec / (1024 * 1024)) }
        return String(format: "%.2f GB/s", bytesPerSec / (1024 * 1024 * 1024))
    }
}
