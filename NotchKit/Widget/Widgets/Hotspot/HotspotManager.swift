import Foundation
import Observation
import os

/// Native manager for the auto-hotspot daemon. Installs the daemon script and
/// plist, loads and unloads the daemon, and reads its log.
@Observable
final class HotspotManager {

    // MARK: - State

    var isActive: Bool = false
    var isInstalled: Bool = false
    var isToggling: Bool = false
    var detectedSSID: String = ""
    var lastActivity: String = ""

    // MARK: - Config (persisted to UserDefaults)

    var ssid: String {
        get { UserDefaults.standard.string(forKey: "hotspotSSID") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "hotspotSSID") }
    }

    var usePassword: Bool {
        get { UserDefaults.standard.bool(forKey: "hotspotUsePassword") }
        set { UserDefaults.standard.set(newValue, forKey: "hotspotUsePassword") }
    }

    var password: String {
        get { UserDefaults.standard.string(forKey: "hotspotPassword") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "hotspotPassword") }
    }

    // MARK: - Constants

    private static let daemonLabel = "com.nick.auto-hotspot"
    private static let plistPath = "/Library/LaunchDaemons/com.nick.auto-hotspot.plist"
    private static let scriptPath = "/Library/Scripts/auto-hotspot.sh"
    private static let logPath = "/Library/Logs/NotchKit/auto-hotspot.log"
    private static let privilegedTimeout: TimeInterval = 20

    private var refreshTimer: Timer?

    // MARK: - Lifecycle

    func start() {
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    // MARK: - Status

    func refresh() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self else { return }

            let installed = FileManager.default.fileExists(atPath: Self.plistPath)

            var active = false
            if installed {
                let result = self.shell("/bin/launchctl print system/\(Self.daemonLabel) 2>/dev/null")
                active = result.exit == 0
            }

            // Parse log for status
            var ssid = ""
            var activity = ""
            if let log = try? String(contentsOfFile: Self.logPath, encoding: .utf8) {
                let lines = log.split(separator: "\n", omittingEmptySubsequences: true)

                // Last line for activity
                if let last = lines.last {
                    let s = String(last)
                    activity = s.count > 20 ? String(s.dropFirst(20)) : s
                }

                // Find SSID from last "hotspot=" match
                for line in lines.reversed() {
                    if let range = line.range(of: "hotspot=([^,]+)", options: .regularExpression) {
                        let match = String(line[range])
                        ssid = match.replacingOccurrences(of: "hotspot=", with: "")
                        break
                    }
                }
            }

            DispatchQueue.main.async {
                self.isInstalled = installed
                self.isActive = active
                self.detectedSSID = ssid
                self.lastActivity = activity
            }
        }
    }

    // MARK: - Toggle

    /// On installs the current script and plist and loads the daemon. Off
    /// unloads it, marks it disabled so a reboot does not load it again, and
    /// deletes the password it saved.
    func toggle() {
        guard !isToggling else { return }

        if !isActive {
            saveConfig()
            return
        }

        isToggling = true
        let command = [
            "launchctl bootout system/\(Self.daemonLabel)",
            "launchctl disable system/\(Self.daemonLabel)",
            "rm -f \(HotspotDaemonScript.savedPasswordPath)",
        ].joined(separator: "; ")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.privileged(command)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self?.isToggling = false
                self?.refresh()
            }
        }
    }

    // MARK: - Save Config

    /// Installs the daemon script and a plist with the current config, then
    /// loads the daemon.
    func saveConfig() {
        let ssid = self.ssid.trimmingCharacters(in: .whitespaces)
        guard !ssid.isEmpty else {
            Logger.widget.error("Refusing to write hotspot plist with empty SSID")
            return
        }
        guard !isToggling else { return }
        isToggling = true
        let pw = usePassword ? password : ""
        // The environment keeps the password out of the daemon's arguments,
        // which every user can read with ps.
        let environment = pw.isEmpty ? "" : """

          <key>EnvironmentVariables</key>
          <dict>
            <key>HOTSPOT_PASSWORD</key>
            <string>\(escapeXML(pw))</string>
          </dict>
        """

        let plist = """
        <?xml version="1.0" encoding="UTF-8" ?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
          "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
          <key>Label</key>
          <string>\(Self.daemonLabel)</string>
          <key>ProgramArguments</key>
          <array>
            <string>/bin/bash</string>
            <string>\(Self.scriptPath)</string>
            <string>\(escapeXML(ssid))</string>
            <string>\(escapeXML(Bundle.main.executablePath ?? ""))</string>
          </array>\(environment)
          <key>RunAtLoad</key>
          <true/>
          <key>KeepAlive</key>
          <true/>
          <key>StandardOutPath</key>
          <string>/dev/null</string>
          <key>StandardErrorPath</key>
          <string>/dev/null</string>
        </dict>
        </plist>
        """

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            // The file contents travel inside the privileged command as
            // base64. Staging them in a temp file would let another process
            // of this user swap the file before root copies it.
            let script = Self.base64(HotspotDaemonScript.source)
            let encodedPlist = Self.base64(plist)
            let service = "system/\(Self.daemonLabel)"
            let bootstrap = "launchctl bootstrap system \(Self.plistPath)"
            // The old daemon can take a few seconds to exit after bootout, and
            // bootstrap fails while it is still loaded, so retry once.
            let commands = [
                "mkdir -p /Library/Scripts",
                "echo \(script) | /usr/bin/base64 -D > \(Self.scriptPath)",
                "chown root:wheel \(Self.scriptPath)",
                "chmod 755 \(Self.scriptPath)",
                "{ umask 077; echo \(encodedPlist) | /usr/bin/base64 -D > \(Self.plistPath); }",
                "chown root:wheel \(Self.plistPath)",
                "chmod 600 \(Self.plistPath)",
                "launchctl enable \(service)",
                "{ launchctl bootout \(service) 2>/dev/null || true; }",
                "{ \(bootstrap) || { sleep 3; \(bootstrap); }; }",
            ].joined(separator: " && ")

            self?.privileged(commands)

            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self?.isToggling = false
                self?.refresh()
            }
        }
    }

    // MARK: - Preferred Networks

    /// Returns SSIDs the user has previously joined on the Wi-Fi interface.
    /// Synchronous shell-out — call from a background queue.
    func preferredSSIDs() -> [String] {
        let ifaceCmd = "networksetup -listnetworkserviceorder | sed -En 's/^\\(Hardware Port: (Wi-Fi|AirPort).* Device: (en[0-9]+)\\)$/\\2/p' | head -1"
        let iface = shell(ifaceCmd).output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !iface.isEmpty else { return [] }

        let result = shell("networksetup -listpreferredwirelessnetworks \(iface)")
        guard result.exit == 0 else { return [] }

        return result.output
            .split(separator: "\n", omittingEmptySubsequences: true)
            .dropFirst()  // header: "Preferred networks on enX:"
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .sorted { lhs, rhs in
                let lhsApple = lhs.localizedCaseInsensitiveContains("iPhone") || lhs.localizedCaseInsensitiveContains("iPad")
                let rhsApple = rhs.localizedCaseInsensitiveContains("iPhone") || rhs.localizedCaseInsensitiveContains("iPad")
                if lhsApple != rhsApple { return lhsApple }
                return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
            }
    }

    // MARK: - Helpers

    private func shell(_ command: String) -> (output: String, exit: Int32) {
        let r = Shell.run(command, timeout: 10)
        if r.timedOut {
            Logger.widget.warning("Hotspot shell timeout: \(command.prefix(80))")
        }
        return (r.output, r.exit)
    }

    private func privileged(_ command: String) {
        // Try passwordless sudo first.
        if canSudoWithoutPassword() {
            if !runAsRootOverStdin(command) {
                Logger.widget.error("Hotspot privileged command failed under sudo")
            }
            return
        }

        // Fall back to an admin prompt. This path puts the command text in
        // the argument list of the shell that runs it, because
        // `do shell script` has no other way to pass it. `do shell script` hands the string to
        // the shell unchanged, so only AppleScript's own string escapes apply.
        let escaped = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let src = "do shell script \"\(escaped)\" with administrator privileges"
        var error: NSDictionary?
        NSAppleScript(source: src)?.executeAndReturnError(&error)
        if let error {
            Logger.widget.error("Hotspot privileged command failed: \(error)")
        }
    }

    private func canSudoWithoutPassword() -> Bool {
        Shell.run(executable: "/usr/bin/sudo", args: ["-n", "/usr/bin/true"], timeout: 5).exit == 0
    }

    /// Feeds the command to a root shell on stdin. Its text can hold the
    /// password override, and any user can read process arguments with ps.
    private func runAsRootOverStdin(_ command: String) -> Bool {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        task.arguments = ["-n", "/bin/sh", "-s"]
        let input = Pipe()
        task.standardInput = input
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice

        do {
            try task.run()
            try input.fileHandleForWriting.write(contentsOf: Data(command.utf8))
            try input.fileHandleForWriting.close()
        } catch {
            Logger.widget.error("Failed to run hotspot privileged command: \(error.localizedDescription)")
            if task.isRunning { task.terminate() }
            return false
        }

        let timeout = DispatchWorkItem { if task.isRunning { task.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + Self.privilegedTimeout, execute: timeout)
        task.waitUntilExit()
        timeout.cancel()
        return task.terminationStatus == 0
    }

    private static func base64(_ s: String) -> String {
        Data(s.utf8).base64EncodedString()
    }

    private func escapeXML(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
         .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
