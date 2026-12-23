import CoreGraphics
import Foundation
import IOKit
import IOKit.pwr_mgt
import os

/// What the lid controller knows at one moment, and what follows from it.
struct LidDisplaySnapshot: Equatable {
    var isLidClosed: Bool
    var isSleepDisabled: Bool
    var isBuiltInDisplayAwake: Bool
    var hasExternalDisplay: Bool
    var secondsSinceLidClosed: TimeInterval
    var secondsSinceLastInput: TimeInterval

    /// Closing the lid can itself register as trackpad or keyboard input, so
    /// input is ignored for this long after the lid closes.
    static let settlingPeriod: TimeInterval = 15

    /// After the settling period, someone may be controlling the Mac remotely.
    /// Leave the display on until they have been idle for this long.
    static let idlePeriod: TimeInterval = 60

    var shouldSleepDisplay: Bool {
        guard isLidClosed, isSleepDisabled, isBuiltInDisplayAwake, !hasExternalDisplay else { return false }
        return secondsSinceLidClosed < Self.settlingPeriod || secondsSinceLastInput >= Self.idlePeriod
    }
}

/// Turns the display off when the lid closes while Nosleep keeps the Mac awake.
///
/// `pmset disablesleep 1` also stops macOS from turning the panel off on lid
/// close. This asks macOS for ordinary display sleep (`pmset displaysleepnow`),
/// which cuts panel power and leaves the Mac running.
///
/// Do not replace this with either of the approaches that were tried before:
/// - Setting the brightness to 0 leaves the panel powered, and a missed restore
///   leaves the user with a dark screen.
/// - Disabling the display through SkyLight (`SLSConfigureDisplayEnabled`)
///   removes the only screen from the layout, and the pointer gets stuck.
///
/// Display sleep changes nothing that has to be restored. If NotchKit dies
/// while the lid is closed, any input or opening the lid wakes the display.
@MainActor
final class LidDisplayController {

    static let enabledKey = "nosleepTurnsDisplayOff"

    private static let recheckInterval: TimeInterval = 5

    private var rootDomain: io_service_t = 0
    private var notificationPort: IONotificationPortRef?
    private var notifier: io_object_t = 0

    /// Runs only while the lid is closed, in case something wakes the display.
    private var recheckTimer: Timer?
    private var lidClosedAt: Date?
    private var didSleepDisplay = false

    // MARK: - Lifecycle

    func start() {
        guard rootDomain == 0 else { return }
        rootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard rootDomain != 0 else {
            Logger.app.error("Lid monitoring unavailable: IOPMrootDomain not found")
            return
        }
        observeRootDomain()
        lidStateMayHaveChanged()
    }

    func stop() {
        recheckTimer?.invalidate()
        recheckTimer = nil
        lidClosedAt = nil
        if notifier != 0 { IOObjectRelease(notifier) }
        notifier = 0
        if let notificationPort { IONotificationPortDestroy(notificationPort) }
        notificationPort = nil
        if rootDomain != 0 { IOObjectRelease(rootDomain) }
        rootDomain = 0
    }

    private func observeRootDomain() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else {
            Logger.app.error("Lid monitoring unavailable: no notification port")
            return
        }
        notificationPort = port
        IONotificationPortSetDispatchQueue(port, .main)

        // The message type is not checked: every root domain message just
        // re-reads the lid state, and there are only a few per sleep or wake.
        let callback: IOServiceInterestCallback = { refcon, _, _, _ in
            guard let refcon else { return }
            let controller = Unmanaged<LidDisplayController>.fromOpaque(refcon).takeUnretainedValue()
            MainActor.assumeIsolated { controller.lidStateMayHaveChanged() }
        }
        let result = IOServiceAddInterestNotification(
            port, rootDomain, kIOGeneralInterest, callback,
            Unmanaged.passUnretained(self).toOpaque(), &notifier
        )
        if result != KERN_SUCCESS {
            Logger.app.error("Lid monitoring unavailable: IOKit error \(result)")
        }
    }

    // MARK: - Lid

    private func lidStateMayHaveChanged() {
        let isClosed = rootDomainFlag("AppleClamshellState")
        guard isClosed != (lidClosedAt != nil) else { return }

        if isClosed {
            lidClosedAt = Date()
            recheckTimer = Timer.scheduledTimer(withTimeInterval: Self.recheckInterval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.sleepDisplayIfNeeded() }
            }
            sleepDisplayIfNeeded()
        } else {
            lidClosedAt = nil
            recheckTimer?.invalidate()
            recheckTimer = nil
            wakeDisplayIfNeeded()
        }
    }

    private func rootDomainFlag(_ key: String) -> Bool {
        let value = IORegistryEntryCreateCFProperty(rootDomain, key as CFString, kCFAllocatorDefault, 0)
        return (value?.takeRetainedValue() as? Bool) ?? false
    }

    // MARK: - Display

    private var isEnabled: Bool {
        UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true
    }

    private func sleepDisplayIfNeeded() {
        guard isEnabled, let snapshot = currentSnapshot(), snapshot.shouldSleepDisplay else { return }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["displaysleepnow"]
        process.terminationHandler = { finished in
            guard finished.terminationStatus != 0 else { return }
            Logger.app.error("pmset displaysleepnow exited with \(finished.terminationStatus)")
        }
        do {
            try process.run()
            didSleepDisplay = true
            Logger.app.notice("Lid closed with Nosleep on: turning the display off")
        } catch {
            Logger.app.error("Could not turn the display off: \(error.localizedDescription)")
        }
    }

    private func wakeDisplayIfNeeded() {
        guard didSleepDisplay else { return }
        didSleepDisplay = false
        var assertion: IOPMAssertionID = 0
        let result = IOPMAssertionDeclareUserActivity(
            "NotchKit lid opened" as CFString, kIOPMUserActiveLocal, &assertion
        )
        if result == kIOReturnSuccess {
            Logger.app.notice("Lid opened: turning the display on")
        } else {
            Logger.app.error("Could not turn the display on: IOKit error \(result)")
        }
    }

    private func currentSnapshot() -> LidDisplaySnapshot? {
        guard let lidClosedAt, let displays = Self.onlineDisplays() else { return nil }
        let builtIn = displays.first { CGDisplayIsBuiltin($0) != 0 }
        return LidDisplaySnapshot(
            isLidClosed: true,
            isSleepDisabled: rootDomainFlag("SleepDisabled"),
            isBuiltInDisplayAwake: builtIn.map { CGDisplayIsAsleep($0) == 0 } ?? false,
            hasExternalDisplay: displays.contains { CGDisplayIsBuiltin($0) == 0 },
            secondsSinceLidClosed: Date().timeIntervalSince(lidClosedAt),
            secondsSinceLastInput: Self.secondsSinceLastInput()
        )
    }

    private static func onlineDisplays() -> [CGDirectDisplayID]? {
        let capacity = 16
        var displays = [CGDirectDisplayID](repeating: 0, count: capacity)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(capacity), &displays, &count) == .success else { return nil }
        return Array(displays.prefix(Int(count)))
    }

    private static func secondsSinceLastInput() -> TimeInterval {
        // kCGAnyInputEventType is a C macro that Swift does not import.
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }
}
