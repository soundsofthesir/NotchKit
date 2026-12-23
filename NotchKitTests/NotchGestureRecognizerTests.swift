import XCTest
@testable import NotchKit

final class NotchGestureRecognizerTests: XCTestCase {

    private let notch = NSRect(x: 100, y: 100, width: 200, height: 40)
    private var cursor = NSPoint(x: 0, y: 0)
    private var recognizer: NotchGestureRecognizer!
    private var enters = 0

    override func setUp() {
        super.setUp()
        enters = 0
        recognizer = NotchGestureRecognizer(
            hoverTracker: HoverTracker(enterDelay: { 0 }, exitDelay: { 0.01 }),
            mouseLocation: { [unowned self] in self.cursor }
        )
        recognizer.onHoverEnter = { [unowned self] in self.enters += 1 }
        recognizer.start()
    }

    override func tearDown() {
        recognizer.stop()
        recognizer = nil
        super.tearDown()
    }

    func testMouseMoveIntoTheNotchEntersHover() {
        recognizer.hitRect = notch

        recognizer.sample(at: NSPoint(x: 200, y: 120))

        XCTAssertEqual(enters, 1)
    }

    /// Without polling, a nook that opens or moves under a still cursor gets
    /// no mouse event; changing the hit rect must sample once by itself.
    func testHitRectChangeUnderStillCursorSamplesImmediately() {
        cursor = NSPoint(x: 200, y: 120)

        recognizer.hitRect = notch

        XCTAssertEqual(enters, 1)
    }

    func testEverySampleIsForwardedForMousePassThrough() {
        var samples: [NSPoint] = []
        recognizer.onPointerSample = { samples.append($0) }

        recognizer.sample(at: NSPoint(x: 5, y: 5))

        XCTAssertEqual(samples, [NSPoint(x: 5, y: 5)])
    }

    /// At rest (closed, not hovering) nothing runs on a timer.
    func testNoTimerWhileClosedAndNotHovering() {
        recognizer.hitRect = notch
        recognizer.sample(at: NSPoint(x: 900, y: 900))

        XCTAssertFalse(recognizer.isSafetyPollRunning)
    }

    func testSafetyPollRunsOnlyWhileTheNookIsActive() {
        recognizer.isNookActive = true
        XCTAssertTrue(recognizer.isSafetyPollRunning)

        recognizer.isNookActive = false
        recognizer.sample(at: NSPoint(x: 900, y: 900))
        XCTAssertFalse(recognizer.isSafetyPollRunning)
    }

    func testStoppedRecognizerIgnoresSamples() {
        recognizer.hitRect = notch
        recognizer.stop()

        recognizer.sample(at: NSPoint(x: 200, y: 120))

        XCTAssertEqual(enters, 0)
    }
}
