import AppKit
import Foundation
import Observation

@Observable
final class FocusManager {

    var currentFocus: String = "Off"
    var isDNDActive = false
    private var refreshTimer: Timer?

    func start() {
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            // Check DND/Focus via the assertions system (most reliable on modern macOS)
            let result = runShell(
                "defaults read com.apple.ncprefs.plist dnd_prefs 2>/dev/null | grep -c userPref",
                timeout: 3
            )
            let assertResult = runShell(
                "pmset -g assertions 2>/dev/null | grep -i 'preventuseridledisplaysleep\\|dnd' | head -1",
                timeout: 3
            )

            // Also check via ControlCenter defaults
            let ccResult = runShell(
                "defaults read com.apple.controlcenter 'NSStatusItem Visible FocusModes' 2>/dev/null",
                timeout: 3
            )
            let focusVisible = ccResult.output.trimmingCharacters(in: .whitespacesAndNewlines) == "1"

            // Most reliable: check if Focus indicator is visible in ControlCenter
            let isDND = focusVisible || result.output.trimmingCharacters(in: .whitespacesAndNewlines) != "0"

            DispatchQueue.main.async {
                self?.isDNDActive = isDND
                self?.currentFocus = isDND ? "Do Not Disturb" : "Off"
            }
        }
    }

    func toggleDND() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            // Toggle via shortcuts (most reliable cross-version approach)
            let script = """
            tell application "System Events"
                tell process "ControlCenter"
                    click menu bar item "Focus" of menu bar 1
                end tell
            end tell
            """
            var error: NSDictionary?
            NSAppleScript(source: script)?.executeAndReturnError(&error)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self?.refresh()
            }
        }
    }

    func openFocusSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Focus") {
            NSWorkspace.shared.open(url)
        }
    }
}
