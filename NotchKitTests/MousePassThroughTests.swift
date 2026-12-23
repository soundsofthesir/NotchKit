import XCTest
@testable import NotchKit

final class MousePassThroughTests: XCTestCase {

    /// The visible nook, in screen coordinates.
    private let content = NSRect(x: 500, y: 700, width: 600, height: 280)

    func testClosedNookAlwaysLetsClicksThrough() {
        XCTAssertTrue(MousePassThrough.ignoresMouse(state: .closed, cursor: NSPoint(x: 800, y: 900), contentRect: content))
    }

    func testOpenNookCatchesClicksOverItsContent() {
        XCTAssertFalse(MousePassThrough.ignoresMouse(state: .open, cursor: NSPoint(x: 800, y: 900), contentRect: content))
        XCTAssertFalse(MousePassThrough.ignoresMouse(state: .expanded, cursor: NSPoint(x: 800, y: 900), contentRect: content))
    }

    /// The transparent part of the window beside the nook: the menu bar or app
    /// underneath must get the click natively, mouse-down and mouse-up alike.
    func testOpenNookLetsClicksThroughBesideItsContent() {
        XCTAssertTrue(MousePassThrough.ignoresMouse(state: .open, cursor: NSPoint(x: 1200, y: 960), contentRect: content))
    }

    func testHoveringNookCatchesClicksOnlyOverTheNotch() {
        XCTAssertFalse(MousePassThrough.ignoresMouse(state: .hovering, cursor: NSPoint(x: 800, y: 900), contentRect: content))
        XCTAssertTrue(MousePassThrough.ignoresMouse(state: .hovering, cursor: NSPoint(x: 100, y: 900), contentRect: content))
    }

    /// The cursor pushed against the top of the screen sits exactly on maxY.
    func testTopEdgeOfTheNookCountsAsInside() {
        XCTAssertFalse(MousePassThrough.ignoresMouse(state: .open, cursor: NSPoint(x: 800, y: content.maxY), contentRect: content))
    }

    /// Before the first content rect is known, behave like the old code: accept
    /// events and let `sendEvent` decide.
    func testUnknownContentRectAcceptsEvents() {
        XCTAssertFalse(MousePassThrough.ignoresMouse(state: .open, cursor: NSPoint(x: 0, y: 0), contentRect: .zero))
    }

    // MARK: - Events delivered to the window

    /// Counts what reaches the nook through the real `sendEvent`.
    @MainActor
    private func interactions(clickAt point: NSPoint) throws -> Int {
        let window = NotchWindow(screen: nil)
        window.setFrame(NSRect(x: 0, y: 0, width: 1200, height: 250), display: false)
        window.activeContentRect = NSRect(x: 300, y: 0, width: 600, height: 250)
        var count = 0
        window.onUserInteraction = { count += 1 }
        let click = try XCTUnwrap(NSEvent.mouseEvent(
            with: .leftMouseDown, location: point, modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        window.sendEvent(click)
        return count
    }

    /// The window accepts the mouse on the top row, so it must also handle the
    /// click. When it disagreed, it re-posted the click to itself forever and
    /// pinned the cursor to the notch.
    @MainActor
    func testClickOnTheTopRowOfTheScreenIsHandled() throws {
        XCTAssertEqual(try interactions(clickAt: NSPoint(x: 600, y: 250)), 1)
    }

    @MainActor
    func testClickInsideTheNookIsHandled() throws {
        XCTAssertEqual(try interactions(clickAt: NSPoint(x: 600, y: 100)), 1)
    }

    @MainActor
    func testClickBesideTheNookIsDropped() throws {
        XCTAssertEqual(try interactions(clickAt: NSPoint(x: 100, y: 100)), 0)
    }
}
