import AppKit

/// Screen-space rects for one nook window, all derived from the frame of the
/// screen it lives on. Pure so each mirrored display gets its own rects, and so
/// the maths is testable without a window server.
struct NookPlacement: Equatable {

    /// The overlay window's frame, top-centred on the screen.
    let windowFrame: NSRect
    /// The notch itself (hardware size plus the user's fine-tuning).
    let notchRect: NSRect
    /// Hover target while closed: the notch plus the activation-zone padding.
    let closedHitRect: NSRect
    /// Hover target while open: the whole window plus a small exit margin.
    let openHitRect: NSRect

    /// Margin around the open window before the cursor counts as having left.
    static let openHitMargin = CGSize(width: 20, height: 10)

    init(screenFrame: NSRect, notchSize: CGSize, nookSize: CGSize, activationPadding: CGFloat) {
        windowFrame = NSRect(
            x: screenFrame.midX - nookSize.width / 2,
            y: screenFrame.maxY - nookSize.height,
            width: nookSize.width,
            height: nookSize.height
        )
        notchRect = NSRect(
            x: screenFrame.midX - notchSize.width / 2,
            y: screenFrame.maxY - notchSize.height,
            width: notchSize.width,
            height: notchSize.height
        )
        // Floor the zone: at 0 padding the hit target collapses to the bare
        // notch rect, which needs pixel-perfect aim and reads as "hover broke".
        // Vertical padding is half the horizontal, the notch's 2:1 zone ratio.
        let padding = max(activationPadding, WindowConstants.minActivationZonePadding)
        closedHitRect = notchRect.insetBy(dx: -padding, dy: -padding * 0.5)
        openHitRect = windowFrame.insetBy(dx: -Self.openHitMargin.width, dy: -Self.openHitMargin.height)
    }
}

/// Decides which displays get a nook window and how to get from the current
/// set of windows to that target with the fewest windows destroyed.
///
/// Rebuilding every window on each display or wake event is what exposed the
/// NSWindow over-release crash; reconciling by display ID keeps windows alive
/// and only moves them.
enum NookDisplayPlan {

    struct Candidate: Equatable {
        let id: CGDirectDisplayID
        /// Has a hardware notch, or simulated notches are enabled.
        let isEligible: Bool
    }

    struct Move: Equatable {
        let from: CGDirectDisplayID
        let to: CGDirectDisplayID
    }

    struct Diff: Equatable {
        /// Windows already on a target display: re-place in case its geometry changed.
        let keep: [CGDirectDisplayID]
        /// Windows whose display is gone, reused for a newly targeted display.
        let moves: [Move]
        let remove: [CGDirectDisplayID]
        let add: [CGDirectDisplayID]
    }

    /// The displays that should show a nook, in screen order.
    static func targets(mirror: Bool, candidates: [Candidate], preferredID: CGDirectDisplayID?) -> [CGDirectDisplayID] {
        if mirror {
            return candidates.filter(\.isEligible).map(\.id)
        }
        guard let preferredID,
              candidates.contains(Candidate(id: preferredID, isEligible: true)) else { return [] }
        return [preferredID]
    }

    static func diff(current: [CGDirectDisplayID], desired: [CGDirectDisplayID]) -> Diff {
        let keep = desired.filter(current.contains)
        let stale = current.filter { !desired.contains($0) }
        let fresh = desired.filter { !current.contains($0) }
        let moves = zip(stale, fresh).map { Move(from: $0, to: $1) }
        return Diff(
            keep: keep,
            moves: moves,
            remove: Array(stale.dropFirst(moves.count)),
            add: Array(fresh.dropFirst(moves.count))
        )
    }
}
