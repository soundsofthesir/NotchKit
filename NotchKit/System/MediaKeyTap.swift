import AppKit
import CoreGraphics
import os

/// Intercepts global media key events (play/pause, next, previous) via CGEventTap.
/// Requires Accessibility permissions. Falls back to listen-only mode if denied.
///
/// IMPORTANT: Must check `hasAccessibilityPermission` before calling `start()`.
/// Creating an intercepting event tap without permission causes a kernel abort.
final class MediaKeyTap {

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    var onPlayPause: (() -> Void)?
    var onNext: (() -> Void)?
    var onPrevious: (() -> Void)?

    // NX key codes for media keys
    private static let NX_KEYTYPE_PLAY: UInt32 = 16
    private static let NX_KEYTYPE_NEXT: UInt32 = 17
    private static let NX_KEYTYPE_PREVIOUS: UInt32 = 18
    private static let NX_KEYTYPE_FAST: UInt32 = 19
    private static let NX_KEYTYPE_REWIND: UInt32 = 20

    /// System-defined event type (value 14). Not available as a named case in newer SDKs.
    private static let systemDefinedEventType: CGEventType = CGEventType(rawValue: 14) ?? .null

    // MARK: - Permission Check

    /// Whether the app has Accessibility permission (required for intercepting event taps).
    static var hasAccessibilityPermission: Bool {
        AXIsProcessTrusted()
    }

    /// Prompt the user for Accessibility permission via the system dialog.
    static func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeRetainedValue(): true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    // MARK: - Lifecycle

    func start() {
        // CRITICAL: Check permission first. Creating a .defaultTap without
        // Accessibility permission causes __abort_with_payload (kernel kill).
        guard Self.hasAccessibilityPermission else {
            Logger.gesture.info("Media key tap: no Accessibility permission, using listen-only mode")
            startListenOnly()
            return
        }

        startIntercepting()
    }

    /// Intercepting mode: consumes media key events so other apps don't see them.
    /// Requires Accessibility permission.
    private func startIntercepting() {
        let mask: CGEventMask = 1 << Self.systemDefinedEventType.rawValue

        let callback: CGEventTapCallBack = { proxy, type, event, refcon in
            guard let refcon else { return Unmanaged.passRetained(event) }
            let tap = Unmanaged<MediaKeyTap>.fromOpaque(refcon).takeUnretainedValue()
            return tap.handleEvent(proxy: proxy, type: type, event: event)
        }

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: selfPtr
        ) else {
            Logger.gesture.warning("Failed to create intercepting event tap, falling back to listen-only")
            startListenOnly()
            return
        }

        self.eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        Logger.gesture.info("Media key tap started (intercepting mode)")
    }

    /// Listen-only mode: observes media key events without consuming them.
    /// Does NOT require Accessibility permission. Other apps still see the events.
    private func startListenOnly() {
        let mask: CGEventMask = 1 << Self.systemDefinedEventType.rawValue

        let callback: CGEventTapCallBack = { proxy, type, event, refcon in
            guard let refcon else { return Unmanaged.passRetained(event) }
            let tap = Unmanaged<MediaKeyTap>.fromOpaque(refcon).takeUnretainedValue()
            // In listen-only mode, always pass the event through
            _ = tap.handleEvent(proxy: proxy, type: type, event: event)
            return Unmanaged.passRetained(event)
        }

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: selfPtr
        ) else {
            Logger.gesture.warning("Failed to create listen-only event tap")
            return
        }

        self.eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        Logger.gesture.info("Media key tap started (listen-only mode)")
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        Logger.gesture.info("Media key tap stopped")
    }

    // MARK: - Event Handling

    private func handleEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        guard type == Self.systemDefinedEventType else {
            return Unmanaged.passRetained(event)
        }

        guard let nsEvent = NSEvent(cgEvent: event), nsEvent.subtype.rawValue == 8 else {
            return Unmanaged.passRetained(event)
        }

        let keyCode = UInt32((nsEvent.data1 & 0xFFFF0000) >> 16)
        let keyFlags = nsEvent.data1 & 0x0000FFFF
        let keyState = (keyFlags & 0xFF00) >> 8
        let isKeyDown = keyState == 0x0A

        guard isKeyDown else {
            return Unmanaged.passRetained(event)
        }

        switch keyCode {
        case Self.NX_KEYTYPE_PLAY:
            onPlayPause?()
            return nil // Consume
        case Self.NX_KEYTYPE_NEXT, Self.NX_KEYTYPE_FAST:
            onNext?()
            return nil
        case Self.NX_KEYTYPE_PREVIOUS, Self.NX_KEYTYPE_REWIND:
            onPrevious?()
            return nil
        default:
            return Unmanaged.passRetained(event)
        }
    }
}
