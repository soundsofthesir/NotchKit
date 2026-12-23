import AppKit
import Foundation
import Observation
import os

/// Reads ProtonVPN connection state from its UserDefaults domain.
@Observable
final class ProtonVPNManager {

    var isInstalled = false
    var isConnected = false
    var isLoading = true
    var serverCountry = ""
    var serverCity = ""
    var serverDomain = ""
    var countryCode = ""

    private var refreshTimer: Timer?
    private static let bundleID = "ch.protonvpn.mac"

    func start() {
        detectInstallation()
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func openApp() {
        if let url = URL(string: "protonvpn://") {
            NSWorkspace.shared.open(url)
        }
    }

    private func detectInstallation() {
        isInstalled = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundleID) != nil
    }

    func refresh() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }

            // Read the plist and decode relevant keys
            let result = runShell("defaults export ch.protonvpn.mac - 2>/dev/null", timeout: 3)
            guard result.exit == 0, !result.output.isEmpty else {
                DispatchQueue.main.async {
                    self.isConnected = false
                    self.isLoading = false
                }
                return
            }

            // Parse plist
            guard let plistData = result.output.data(using: .utf8),
                  let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any] else {
                DispatchQueue.main.async { self.isLoading = false }
                return
            }

            let disconnected = plist["IntentionallyDisconnected"] as? Bool ?? true
            let connected = !disconnected

            // Decode server details from LastPreparingServer (stored as JSON bytes)
            var country = ""
            var city = ""
            var domain = ""
            var code = ""

            if let serverData = plist["LastPreparingServer"] as? Data,
               let json = try? JSONSerialization.jsonObject(with: serverData) as? [String: Any] {
                code = json["entryCountryCode"] as? String ?? ""
                city = json["city"] as? String ?? ""
                domain = json["domain"] as? String ?? ""
                country = Self.countryName(for: code)
            }

            DispatchQueue.main.async {
                self.isConnected = connected
                self.serverCountry = country
                self.serverCity = city
                self.serverDomain = domain
                self.countryCode = code
                self.isInstalled = true
                self.isLoading = false
            }
        }
    }

    /// Country flag emoji from 2-letter code.
    static func flag(for code: String) -> String {
        guard code.count == 2 else { return "" }
        let base: UInt32 = 0x1F1E6 - 0x41  // Regional indicator A
        return code.uppercased().unicodeScalars.compactMap {
            UnicodeScalar(base + $0.value)
        }.map(String.init).joined()
    }

    private static func countryName(for code: String) -> String {
        Locale.current.localizedString(forRegionCode: code) ?? code
    }
}
