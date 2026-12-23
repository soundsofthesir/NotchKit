import AppKit
import Carbon
import os

/// Manages the global hotkey for toggling the nook.
/// Stores the chosen key combo in UserDefaults and re-registers
/// the monitor whenever the shortcut changes.
@Observable
final class HotkeyManager {

    // MARK: - Stored Shortcut

    /// Virtual key code (Carbon `kVK_*` values).
    var keyCode: UInt16 {
        didSet { guard keyCode != oldValue else { return }; save(); reinstall() }
    }

    /// Modifier flags (Command, Option, Control, Shift).
    var modifiers: NSEvent.ModifierFlags {
        didSet { guard modifiers != oldValue else { return }; save(); reinstall() }
    }

    var enabled: Bool {
        didSet { guard enabled != oldValue else { return }; save(); reinstall() }
    }

    /// Whether the app has Accessibility permission.
    var hasAccessibility: Bool = false

    // MARK: - Monitors

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var onToggle: (() -> Void)?

    // MARK: - Init

    init() {
        let defaults = UserDefaults.standard
        self.enabled = defaults.object(forKey: "globalHotkeyEnabled") == nil
            ? true
            : defaults.bool(forKey: "globalHotkeyEnabled")

        let storedCode = UInt16(defaults.integer(forKey: "hotkeyKeyCode"))
        let rawMods = defaults.integer(forKey: "hotkeyModifiers")

        if storedCode == 0 && rawMods == 0 {
            // Default: Option + N
            self.keyCode = UInt16(kVK_ANSI_N)
            self.modifiers = .option
        } else {
            self.keyCode = storedCode
            self.modifiers = NSEvent.ModifierFlags(rawValue: UInt(rawMods))
        }
    }

    // MARK: - Start / Stop

    func start(onToggle: @escaping () -> Void) {
        self.onToggle = onToggle
        checkAccessibility()
        reinstall()
    }

    func stop() {
        removeMonitors()
    }

    // MARK: - Accessibility

    func checkAccessibility() {
        hasAccessibility = AXIsProcessTrusted()
    }

    func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
        // Re-check after a short delay (user may approve immediately)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.checkAccessibility()
            self?.reinstall()
        }
    }

    // MARK: - Display

    /// Human-readable string for the current shortcut.
    var displayString: String {
        var parts: [String] = []
        if modifiers.contains(.control) { parts.append("\u{2303}") }
        if modifiers.contains(.option) { parts.append("\u{2325}") }
        if modifiers.contains(.shift) { parts.append("\u{21E7}") }
        if modifiers.contains(.command) { parts.append("\u{2318}") }
        parts.append(keyName(for: keyCode))
        return parts.joined()
    }

    // MARK: - Private

    private func save() {
        let defaults = UserDefaults.standard
        defaults.set(enabled, forKey: "globalHotkeyEnabled")
        defaults.set(Int(keyCode), forKey: "hotkeyKeyCode")
        defaults.set(Int(modifiers.rawValue), forKey: "hotkeyModifiers")
    }

    private func reinstall() {
        removeMonitors()
        guard enabled else { return }

        let matchFlags = modifiers.intersection([.command, .option, .control, .shift])

        // Global: captures keys when OTHER apps are focused
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return }
            let eventFlags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            guard event.keyCode == self.keyCode, eventFlags == matchFlags else { return }
            DispatchQueue.main.async { self.onToggle?() }
        }

        // Local: captures keys when NotchKit's own windows are focused
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let eventFlags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            guard event.keyCode == self.keyCode, eventFlags == matchFlags else { return event }
            DispatchQueue.main.async { self.onToggle?() }
            return nil // consume the event
        }
    }

    private func removeMonitors() {
        if let m = globalMonitor { NSEvent.removeMonitor(m); globalMonitor = nil }
        if let m = localMonitor { NSEvent.removeMonitor(m); localMonitor = nil }
    }

    // MARK: - Key Name Lookup

    func keyName(for code: UInt16) -> String {
        // Common keys with readable names
        let named: [UInt16: String] = [
            UInt16(kVK_Return): "\u{21A9}",
            UInt16(kVK_Tab): "\u{21E5}",
            UInt16(kVK_Space): "Space",
            UInt16(kVK_Delete): "\u{232B}",
            UInt16(kVK_Escape): "\u{238B}",
            UInt16(kVK_ForwardDelete): "\u{2326}",
            UInt16(kVK_LeftArrow): "\u{2190}",
            UInt16(kVK_RightArrow): "\u{2192}",
            UInt16(kVK_UpArrow): "\u{2191}",
            UInt16(kVK_DownArrow): "\u{2193}",
            UInt16(kVK_F1): "F1", UInt16(kVK_F2): "F2", UInt16(kVK_F3): "F3",
            UInt16(kVK_F4): "F4", UInt16(kVK_F5): "F5", UInt16(kVK_F6): "F6",
            UInt16(kVK_F7): "F7", UInt16(kVK_F8): "F8", UInt16(kVK_F9): "F9",
            UInt16(kVK_F10): "F10", UInt16(kVK_F11): "F11", UInt16(kVK_F12): "F12",
        ]
        if let name = named[code] { return name }

        // Use TISCopyCurrentKeyboardInputSource to convert keyCode → character
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let layoutPtr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return "?"
        }
        let layoutData = unsafeBitCast(layoutPtr, to: CFData.self) as Data
        return layoutData.withUnsafeBytes { rawBuf -> String in
            guard let baseAddress = rawBuf.baseAddress else { return "?" }
            let layout = baseAddress.assumingMemoryBound(to: UCKeyboardLayout.self)
            var deadKeyState: UInt32 = 0
            var length: Int = 0
            var chars = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(
                layout,
                code,
                UInt16(kUCKeyActionDisplay),
                0, // no modifiers for display
                UInt32(LMGetKbdType()),
                UInt32(kUCKeyTranslateNoDeadKeysBit),
                &deadKeyState,
                chars.count,
                &length,
                &chars
            )
            guard status == noErr, length > 0 else { return "?" }
            return String(utf16CodeUnits: chars, count: length).uppercased()
        }
    }
}
