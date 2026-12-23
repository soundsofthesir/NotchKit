import AppKit
import CoreGraphics

extension NSScreen {

    /// The built-in display screen, or nil if only external monitors are connected.
    /// Uses safeAreaInsets as the primary signal -- only the built-in notched display
    /// has a nonzero top safe area inset.
    static var builtIn: NSScreen? {
        if let notched = screens.first(where: { $0.safeAreaInsets.top > 0 }) {
            return notched
        }
        return main
    }

    /// The screen the user has chosen for the nook, falling back to built-in.
    /// Reads `preferredDisplayID` from UserDefaults. A value of 0 means "auto".
    static var preferred: NSScreen? {
        let storedID = UInt32(UserDefaults.standard.integer(forKey: "preferredDisplayID"))
        if storedID != 0, let match = screens.first(where: { $0.displayID == storedID }) {
            return match
        }
        return builtIn
    }

    /// The CGDirectDisplayID for this screen.
    var displayID: CGDirectDisplayID {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return deviceDescription[key] as? CGDirectDisplayID ?? CGMainDisplayID()
    }

    /// Whether this screen has a camera housing notch (safeAreaInsets.top > 0).
    var hasNotch: Bool {
        safeAreaInsets.top > 0
    }

    /// Human-readable name for this screen.
    var displayName: String {
        localizedName
    }
}
