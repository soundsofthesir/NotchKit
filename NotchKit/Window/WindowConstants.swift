import Foundation

/// Constants for notch geometry and nook sizing.
enum WindowConstants {

    /// The default notch width in points (consistent across all current MacBook Pro/Air models).
    static let defaultNotchWidth: CGFloat = 180

    /// Corner radius of the notch shape.
    static let notchCornerRadius: CGFloat = 8

    /// The expanded nook width.
    static let nookWidth: CGFloat = 820

    /// The expanded nook height (from top of screen downward).
    /// Reduced from 380 since the top bar now sits at menu bar height inside the notch row.
    static let nookHeight: CGFloat = 340

    /// Padding inside the nook container.
    static let nookPadding: CGFloat = 10

    /// Minimum width per grid cell in points. Prevents widgets from crushing.
    static let minimumCellWidth: CGFloat = 96

    /// How much the notch expands on hover (before fully opening).
    static let hoverExpandWidth: CGFloat = 240

    /// How much the notch expands vertically on hover.
    static let hoverExpandHeight: CGFloat = 42

    /// Animation duration for opening the nook.
    static let openDuration: TimeInterval = 0.35

    /// Animation duration for closing the nook.
    static let closeDuration: TimeInterval = 0.25

    /// Animation duration for the hover expansion.
    static let hoverDuration: TimeInterval = 0.2

    /// Extra padding around the notch shape for ripple indicator overlays.
    static let rippleFramePadding = CGSize(width: 200, height: 100)

    /// Default horizontal padding (points) added around the notch to form the
    /// hover/activation zone. Larger = the nook reacts before the cursor reaches
    /// the notch itself. User-adjustable via the `activationZonePadding` setting.
    /// The vertical padding is derived as half this value.
    static let defaultActivationZonePadding: CGFloat = 30

    /// Smallest activation zone we allow regardless of the user setting -- a
    /// zero-padding zone collapses to the bare notch rect and is effectively
    /// unusable (requires pixel-perfect hover).
    static let minActivationZonePadding: CGFloat = 8
}
