import XCTest
@testable import NotchKit

final class NotchDetectorTests: XCTestCase {

    func testDefaultGeometry() {
        let geo = NotchGeometry.default
        XCTAssertEqual(geo.width, 180)
        XCTAssertEqual(geo.height, 32)
        XCTAssertEqual(geo.cornerRadius, 8)
    }

    func testDetectorReturnsGeometryOnNotchedDisplay() {
        let detector = NotchDetector()
        // This test only passes on a MacBook with a notch
        // On CI or external monitors, detect() returns nil
        let result = detector.detect()
        if let result {
            XCTAssertGreaterThan(result.width, 0)
            XCTAssertGreaterThan(result.height, 0)
        }
    }
}
