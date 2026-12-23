import XCTest
@testable import NotchKit

final class LidDisplaySnapshotTests: XCTestCase {

    /// The lid has just closed on a Mac that Nosleep is keeping awake.
    private let justClosed = LidDisplaySnapshot(
        isLidClosed: true,
        isSleepDisabled: true,
        isBuiltInDisplayAwake: true,
        hasExternalDisplay: false,
        secondsSinceLidClosed: 0,
        secondsSinceLastInput: 0
    )

    private func variant(_ change: (inout LidDisplaySnapshot) -> Void) -> LidDisplaySnapshot {
        var copy = justClosed
        change(&copy)
        return copy
    }

    func testDisplaySleepsWhenLidClosesWithNosleepOn() {
        XCTAssertTrue(justClosed.shouldSleepDisplay)
    }

    func testDisplayStaysOnWhileLidIsOpen() {
        XCTAssertFalse(variant { $0.isLidClosed = false }.shouldSleepDisplay)
    }

    func testMacOSHandlesTheLidWhenNosleepIsOff() {
        XCTAssertFalse(variant { $0.isSleepDisabled = false }.shouldSleepDisplay)
    }

    func testExternalDisplayIsNeverTurnedOff() {
        XCTAssertFalse(variant { $0.hasExternalDisplay = true }.shouldSleepDisplay)
    }

    func testNothingHappensWhenDisplayIsAlreadyAsleep() {
        XCTAssertFalse(variant { $0.isBuiltInDisplayAwake = false }.shouldSleepDisplay)
    }

    func testRemoteUseWithLidClosedKeepsDisplayOn() {
        XCTAssertFalse(variant {
            $0.secondsSinceLidClosed = 600
            $0.secondsSinceLastInput = 5
        }.shouldSleepDisplay)
    }

    func testDisplayWokenWhileLidClosedSleepsAgainOnceIdle() {
        XCTAssertTrue(variant {
            $0.secondsSinceLidClosed = 600
            $0.secondsSinceLastInput = 60
        }.shouldSleepDisplay)
    }
}
