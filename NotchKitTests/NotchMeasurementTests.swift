import XCTest
@testable import NotchKit

final class NotchMeasurementTests: XCTestCase {

    // MARK: - Camera width

    /// Values read from a 14" MacBook Pro (1710pt wide display).
    func testCameraWidthIsTheGapBetweenTheMenuBarAreas() {
        let left = NSRect(x: 0, y: 1074, width: 751, height: 38)
        let right = NSRect(x: 960, y: 1074, width: 750, height: 38)

        XCTAssertEqual(NotchMeasurement.cameraWidth(left: left, right: right), 209)
    }

    func testCameraWidthIsNilWithoutBothAreas() {
        let area = NSRect(x: 0, y: 0, width: 100, height: 38)

        XCTAssertNil(NotchMeasurement.cameraWidth(left: nil, right: area))
        XCTAssertNil(NotchMeasurement.cameraWidth(left: area, right: nil))
    }

    func testCameraWidthIsNilWhenAreasOverlap() {
        let left = NSRect(x: 0, y: 0, width: 500, height: 38)
        let right = NSRect(x: 400, y: 0, width: 500, height: 38)

        XCTAssertNil(NotchMeasurement.cameraWidth(left: left, right: right))
    }

    // MARK: - One-time adjustment migration

    /// The user had tuned the 180pt guess up to the real 209pt by hand. Once the
    /// width is measured, the same visual width needs no adjustment.
    func testHandTunedAdjustmentKeepsTheSameVisualWidth() {
        XCTAssertEqual(NotchMeasurement.migratedWidthAdjust(current: 29, measuredWidth: 209), 0)
        let legacy = Double(WindowConstants.defaultNotchWidth)
        XCTAssertEqual(NotchMeasurement.migratedWidthAdjust(current: 10, measuredWidth: 209), 10 - (209 - legacy))
    }

    /// Never tuned: they get the real width rather than the old guess.
    func testUntunedAdjustmentStaysZero() {
        XCTAssertEqual(NotchMeasurement.migratedWidthAdjust(current: 0, measuredWidth: 209), 0)
    }
}
