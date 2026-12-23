import Foundation
import Observation

/// Shows network diagnostics: interface, DNS, public IP, latency.
@Observable
final class NetworkDebugManager {

    var activeInterface: String = ""
    var localIP: String = ""
    var publicIP: String = ""
    var dnsServers: [String] = []
    var gatewayIP: String = ""
    var latencyMs: Double?
    private var refreshTimer: Timer?

    func start() {
        refresh()
        let interval = UserDefaults.standard.object(forKey: "networkRefreshInterval") != nil
            ? Double(UserDefaults.standard.integer(forKey: "networkRefreshInterval")) : 10
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let iface = Self.activeInterface()
            let local = Self.localIP(interface: iface)
            let dns = Self.dnsServers()
            let gw = Self.gateway()
            let pub = Self.publicIP()
            let ping = Self.latency()

            DispatchQueue.main.async {
                self?.activeInterface = iface
                self?.localIP = local
                self?.dnsServers = dns
                self?.gatewayIP = gw
                self?.publicIP = pub
                self?.latencyMs = ping
            }
        }
    }

    private static func activeInterface() -> String {
        let result = runShell("route -n get default 2>/dev/null | awk '/interface:/ {print $2}'", timeout: 3)
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func localIP(interface: String) -> String {
        guard !interface.isEmpty else { return "" }
        let result = runShell("ipconfig getifaddr \(interface) 2>/dev/null", timeout: 3)
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func dnsServers() -> [String] {
        let result = runShell("scutil --dns 2>/dev/null | awk '/nameserver\\[/ {print $3}' | head -4 | sort -u", timeout: 3)
        return result.output.split(separator: "\n", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private static func gateway() -> String {
        let result = runShell("route -n get default 2>/dev/null | awk '/gateway:/ {print $2}'", timeout: 3)
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func publicIP() -> String {
        let result = runShell("curl -s --connect-timeout 3 ifconfig.me 2>/dev/null", timeout: 5)
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func latency() -> Double? {
        let target = UserDefaults.standard.string(forKey: "networkPingTarget") ?? "1.1.1.1"
        let result = runShell("ping -c 1 -t 3 \(shellEscape(target)) 2>/dev/null | tail -1 | awk -F/ '{print $5}'", timeout: 5)
        return Double(result.output.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
