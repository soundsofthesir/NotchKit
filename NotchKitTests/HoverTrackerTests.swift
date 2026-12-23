import XCTest
@testable import NotchKit

final class HoverTrackerTests: XCTestCase {

    private let hitRect = NSRect(x: 100, y: 100, width: 200, height: 40)
    private let inside = NSPoint(x: 200, y: 120)
    private let outside = NSPoint(x: 200, y: 10)

    private func makeTracker(exitDelay: TimeInterval = 0.01) -> HoverTracker {
        HoverTracker(enterDelay: { 0 }, exitDelay: { exitDelay })
    }

    func testEnteringFiresOnceNotOnEveryPoll() {
        let tracker = makeTracker()
        var enters = 0
        tracker.onHoverEnter = { enters += 1 }

        tracker.update(mouseLocation: inside, hitRect: hitRect)
        tracker.update(mouseLocation: inside, hitRect: hitRect)
        tracker.update(mouseLocation: inside, hitRect: hitRect)

        XCTAssertEqual(enters, 1)
        XCTAssertTrue(tracker.isHovering)
    }

    func testCursorOutsideNeverEnters() {
        let tracker = makeTracker()
        var enters = 0
        tracker.onHoverEnter = { enters += 1 }

        tracker.update(mouseLocation: outside, hitRect: hitRect)

        XCTAssertEqual(enters, 0)
        XCTAssertFalse(tracker.isHovering)
    }

    func testLeavingFiresExitAfterTheDelay() {
        let tracker = makeTracker()
        let exited = expectation(description: "hover exit")
        tracker.onHoverExit = { exited.fulfill() }

        tracker.update(mouseLocation: inside, hitRect: hitRect)
        tracker.update(mouseLocation: outside, hitRect: hitRect)

        wait(for: [exited], timeout: 1)
        XCTAssertFalse(tracker.isHovering)
    }

    /// Brushing past the edge must not close the nook.
    func testComingBackBeforeTheDelayCancelsTheExit() {
        let tracker = makeTracker(exitDelay: 0.05)
        let exited = expectation(description: "no hover exit")
        exited.isInverted = true
        tracker.onHoverExit = { exited.fulfill() }

        tracker.update(mouseLocation: inside, hitRect: hitRect)
        tracker.update(mouseLocation: outside, hitRect: hitRect)
        tracker.update(mouseLocation: inside, hitRect: hitRect)

        wait(for: [exited], timeout: 0.2)
        XCTAssertTrue(tracker.isHovering)
    }

    /// An already-open nook is hovered on contact without re-firing enter.
    func testActiveNookMarksHoverWithoutEnterCallback() {
        let tracker = makeTracker()
        var enters = 0
        tracker.onHoverEnter = { enters += 1 }

        tracker.update(mouseLocation: inside, hitRect: hitRect, isNookActive: true)

        XCTAssertEqual(enters, 0)
        XCTAssertTrue(tracker.isHovering)
    }

    func testOpenNookClosesWhenCursorLeavesEvenWithoutHover() {
        let tracker = makeTracker()
        let exited = expectation(description: "hover exit")
        tracker.onHoverExit = { exited.fulfill() }

        tracker.update(mouseLocation: outside, hitRect: hitRect, isNookActive: true)

        wait(for: [exited], timeout: 1)
    }
}
