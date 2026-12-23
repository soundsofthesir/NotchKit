import Foundation
import os

/// os_signpost instrumentation for the notch open/close path.
///
/// Everything lands in Instruments' "Points of Interest" track (or the
/// os_signpost instrument, filtered to category `PointsOfInterest`), so a
/// recording with the SwiftUI or Animation Hitches template shows exactly
/// which frames belong to which transition. Signposts cost almost nothing
/// when no tool is recording, so they stay enabled in release builds.
///
/// Intervals:
/// - `Notch Transition`: state change -> SwiftUI animation completion.
///   Brackets the whole visible animation; metadata is "from -> to".
/// - `Window State`: NotchAnimator applying level/mouse/key state. The gap
///   between this and the transition's start is the observation hop.
/// - `Widget Host`: one per widget hosting view built.
/// - `Web Widget`: WKWebView creation for a web plugin.
///
/// Events: `Hover Enter`, `Tap`, `Swipe` (input recognised).
/// `Widget Host` and `Web Widget` fire at launch, not per open: the nook's
/// content stays mounted while closed.
@MainActor
enum NotchSignposts {

    nonisolated static let signposter = OSSignposter(
        subsystem: Bundle.main.bundleIdentifier ?? "com.notchkit",
        category: .pointsOfInterest
    )

    private static var transition: OSSignpostIntervalState?
    /// Bumped per transition so a stale animation completion (from a
    /// transition that was interrupted) can't end its successor's interval.
    private static var generation = 0

    // MARK: - Transition

    /// Start timing a state transition, closing any still-open one first.
    static func beginTransition(from old: NotchViewModel.State, to new: NotchViewModel.State) {
        if let transition {
            signposter.endInterval("Notch Transition", transition, "interrupted")
        }
        generation += 1
        transition = signposter.beginInterval(
            "Notch Transition",
            id: signposter.makeSignpostID(),
            "\(old.rawValue, privacy: .public) -> \(new.rawValue, privacy: .public)"
        )
    }

    /// Token for the transition in flight; pass it back to `endTransition`.
    static var currentGeneration: Int { generation }

    /// End the transition started under `token`, if it is still the current one.
    static func endTransition(_ token: Int) {
        guard token == generation, let transition else { return }
        signposter.endInterval("Notch Transition", transition)
        self.transition = nil
    }

    // MARK: - Events

    static func hoverEnter() { signposter.emitEvent("Hover Enter") }
    static func tap() { signposter.emitEvent("Tap") }
    static func swipe() { signposter.emitEvent("Swipe") }
}
