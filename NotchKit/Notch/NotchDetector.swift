import AppKit
import CoreGraphics
import os

/// Geometry of the hardware notch on the built-in display.
struct NotchGeometry: Equatable {
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat
    let screenID: CGDirectDisplayID

    /// The center-X position of the notch on the screen (in screen coordinates).
    let centerX: CGFloat

    /// The top-Y position of the notch (top of screen in AppKit coordinates).
    let topY: CGFloat

    static let `default` = NotchGeometry(
        width: 180, height: 32, cornerRadius: 8,
        screenID: CGMainDisplayID(), centerX: 0, topY: 0
    )
}

/// Detects the notch geometry on the preferred display.
/// For screens without a hardware notch, returns a simulated geometry
/// if the user has enabled "Enable on non-notch screens".
struct NotchDetector {

    func detect(on screen: NSScreen? = nil) -> NotchGeometry? {
        guard let screen = screen ?? NSScreen.preferred else {
            Logger.notch.info("No display found")
            return nil
        }

        let frame = screen.frame
        let topInset = screen.safeAreaInsets.top

        if topInset > 0 {
            // Real hardware notch: measure the camera housing between the two
            // menu bar areas; the 180pt constant is only a fallback.
            let measured = NotchMeasurement.cameraWidth(
                left: screen.auxiliaryTopLeftArea,
                right: screen.auxiliaryTopRightArea
            )
            let geometry = NotchGeometry(
                width: measured ?? WindowConstants.defaultNotchWidth,
                height: topInset,
                cornerRadius: WindowConstants.notchCornerRadius,
                screenID: screen.displayID,
                centerX: frame.midX,
                topY: frame.maxY
            )
            Logger.notch.info("Notch detected: \(geometry.width)x\(geometry.height) on \(screen.displayName)")
            return geometry
        }

        // No hardware notch — check if user wants simulated notch
        let allowNonNotch = UserDefaults.standard.bool(forKey: "enableOnNonNotchScreens")
        guard allowNonNotch else {
            Logger.notch.info("Display \(screen.displayName) has no notch (safeAreaInsets.top = 0)")
            return nil
        }

        // Simulated notch geometry for non-notch screens
        let simulated = NotchGeometry(
            width: WindowConstants.defaultNotchWidth,
            height: 32,
            cornerRadius: WindowConstants.notchCornerRadius,
            screenID: screen.displayID,
            centerX: frame.midX,
            topY: frame.maxY
        )
        Logger.notch.info("Simulated notch on \(screen.displayName): \(simulated.width)x\(simulated.height)")
        return simulated
    }
}

/// Pure helpers for measuring the hardware notch.
enum NotchMeasurement {

    /// Width of the camera housing: the gap between the menu bar areas either
    /// side of it. Nil when either area is missing or they overlap.
    static func cameraWidth(left: NSRect?, right: NSRect?) -> CGFloat? {
        guard let left, let right else { return nil }
        let width = right.minX - left.maxX
        return width > 0 ? width : nil
    }

    /// The fine-tuning value that keeps the same on-screen notch width now that
    /// the width is measured instead of assumed to be 180pt. An untouched (zero)
    /// adjustment stays zero so those users get the real width.
    static func migratedWidthAdjust(current: Double, measuredWidth: CGFloat) -> Double {
        guard current != 0 else { return 0 }
        return current - Double(measuredWidth - WindowConstants.defaultNotchWidth)
    }

    private static let migrationKey = "notchWidthAdjustMigratedToMeasured"

    /// One-time rewrite of `notchWidthAdjust` for users who hand-tuned the old
    /// 180pt guess. Runs once per install, on the first launch with a notched
    /// display. (If iCloud settings sync is ever switched on, run this after its
    /// initial pull or the pull will restore the pre-migration value.)
    @MainActor
    static func migrateLegacyWidthAdjustIfNeeded(defaults: UserDefaults = .standard) {
        // The unit tests run inside the app (TEST_HOST) against the user's real
        // defaults domain; never rewrite their settings from a test run.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil,
              !defaults.bool(forKey: migrationKey),
              // The adjustment is global but was tuned against the nook's
              // screen; only translate it when that screen is the notched one.
              let screen = NSScreen.preferred, screen.hasNotch,
              let measured = cameraWidth(left: screen.auxiliaryTopLeftArea, right: screen.auxiliaryTopRightArea)
        else { return }
        let current = defaults.double(forKey: "notchWidthAdjust")
        let migrated = migratedWidthAdjust(current: current, measuredWidth: measured)
        defaults.set(migrated, forKey: "notchWidthAdjust")
        defaults.set(true, forKey: migrationKey)
        Logger.notch.log("Notch width now measured (\(measured)pt); fine-tuning \(current) -> \(migrated)")
    }
}
