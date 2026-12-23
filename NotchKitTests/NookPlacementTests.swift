import XCTest
@testable import NotchKit

final class NookPlacementTests: XCTestCase {

    private let notch = CGSize(width: 180, height: 32)
    private let nook = CGSize(width: 820, height: 340)

    func testPlacementOnPrimaryScreenCentresOnTopEdge() {
        let screen = NSRect(x: 0, y: 0, width: 1512, height: 982)

        let p = NookPlacement(screenFrame: screen, notchSize: notch, nookSize: nook, activationPadding: 30)

        XCTAssertEqual(p.windowFrame, NSRect(x: 346, y: 642, width: 820, height: 340))
        XCTAssertEqual(p.notchRect, NSRect(x: 666, y: 950, width: 180, height: 32))
        XCTAssertEqual(p.closedHitRect, NSRect(x: 636, y: 935, width: 240, height: 62))
        XCTAssertEqual(p.openHitRect, NSRect(x: 326, y: 632, width: 860, height: 360))
    }

    /// Regression: mirror mode placed every window's hit rects on the preferred
    /// screen, so hovering the nook on a second display did nothing.
    func testPlacementOnSecondaryScreenStaysOnThatScreen() {
        let secondary = NSRect(x: 1512, y: -200, width: 2560, height: 1440)

        let p = NookPlacement(screenFrame: secondary, notchSize: notch, nookSize: nook, activationPadding: 30)

        XCTAssertEqual(p.notchRect.midX, secondary.midX)
        XCTAssertEqual(p.notchRect.maxY, secondary.maxY)
        XCTAssertTrue(secondary.contains(p.notchRect))
        XCTAssertTrue(secondary.contains(p.windowFrame))
        XCTAssertEqual(p.windowFrame.midX, secondary.midX)
    }

    func testActivationPaddingIsFlooredSoTheZoneNeverCollapses() {
        let screen = NSRect(x: 0, y: 0, width: 1512, height: 982)

        let p = NookPlacement(screenFrame: screen, notchSize: notch, nookSize: nook, activationPadding: 0)

        let floor = WindowConstants.minActivationZonePadding
        XCTAssertEqual(p.closedHitRect, p.notchRect.insetBy(dx: -floor, dy: -floor * 0.5))
    }
}

final class NookDisplayPlanTests: XCTestCase {

    private typealias Candidate = NookDisplayPlan.Candidate

    // MARK: - Targets

    func testMirrorTargetsEveryEligibleScreenInOrder() {
        let candidates = [Candidate(id: 1, isEligible: true), Candidate(id: 2, isEligible: false), Candidate(id: 3, isEligible: true)]

        XCTAssertEqual(NookDisplayPlan.targets(mirror: true, candidates: candidates, preferredID: 1), [1, 3])
    }

    func testSingleModeTargetsOnlyThePreferredScreen() {
        let candidates = [Candidate(id: 1, isEligible: true), Candidate(id: 2, isEligible: true)]

        XCTAssertEqual(NookDisplayPlan.targets(mirror: false, candidates: candidates, preferredID: 2), [2])
    }

    func testSingleModeTargetsNothingWhenPreferredScreenIsIneligible() {
        let candidates = [Candidate(id: 1, isEligible: false)]

        XCTAssertEqual(NookDisplayPlan.targets(mirror: false, candidates: candidates, preferredID: 1), [])
    }

    // MARK: - Diff

    func testUnchangedDisplaysKeepEveryWindow() {
        let diff = NookDisplayPlan.diff(current: [1, 2], desired: [1, 2])

        XCTAssertEqual(diff, .init(keep: [1, 2], moves: [], remove: [], add: []))
    }

    func testUnpluggedDisplayRemovesOnlyItsWindow() {
        let diff = NookDisplayPlan.diff(current: [1, 2], desired: [1])

        XCTAssertEqual(diff, .init(keep: [1], moves: [], remove: [2], add: []))
    }

    func testPluggedInDisplayAddsOnlyItsWindow() {
        let diff = NookDisplayPlan.diff(current: [1], desired: [1, 2])

        XCTAssertEqual(diff, .init(keep: [1], moves: [], remove: [], add: [2]))
    }

    /// Switching the preferred display (or closing the lid onto an external
    /// monitor) moves the existing window instead of destroying it.
    func testChangedTargetReusesTheExistingWindow() {
        let diff = NookDisplayPlan.diff(current: [1], desired: [2])

        XCTAssertEqual(diff, .init(keep: [], moves: [.init(from: 1, to: 2)], remove: [], add: []))
    }

    func testKeptWindowsSurviveAlongsideAMove() {
        let diff = NookDisplayPlan.diff(current: [1, 2], desired: [1, 3])

        XCTAssertEqual(diff, .init(keep: [1], moves: [.init(from: 2, to: 3)], remove: [], add: []))
    }

    func testMovesPairUpAndLeftoversAreRemoved() {
        let diff = NookDisplayPlan.diff(current: [1, 2], desired: [3])

        XCTAssertEqual(diff, .init(keep: [], moves: [.init(from: 1, to: 3)], remove: [2], add: []))
    }

    func testMovesPairUpAndLeftoversAreAdded() {
        let diff = NookDisplayPlan.diff(current: [1], desired: [2, 3])

        XCTAssertEqual(diff, .init(keep: [], moves: [.init(from: 1, to: 2)], remove: [], add: [3]))
    }

    func testSingleModeWithoutAnyScreenTargetsNothing() {
        XCTAssertEqual(NookDisplayPlan.targets(mirror: false, candidates: [], preferredID: nil), [])
    }

    func testNoEligibleDisplaysRemovesEveryWindow() {
        let diff = NookDisplayPlan.diff(current: [1, 2], desired: [])

        XCTAssertEqual(diff, .init(keep: [], moves: [], remove: [1, 2], add: []))
    }
}
