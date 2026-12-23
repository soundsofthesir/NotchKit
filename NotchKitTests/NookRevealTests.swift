import SwiftUI
import XCTest
@testable import NotchKit

final class NookRevealTests: XCTestCase {

    private let window = CGRect(x: 0, y: 0, width: 820, height: 340)

    // MARK: - NotchRevealShape

    func testRevealIsTopCentredAtRequestedSize() {
        let shape = NotchRevealShape(revealWidth: 200, revealHeight: 32, bottomRadius: 8)

        let bounds = shape.path(in: window).boundingRect

        XCTAssertEqual(bounds.minX, 310, accuracy: 0.001)
        XCTAssertEqual(bounds.width, 200, accuracy: 0.001)
        XCTAssertEqual(bounds.minY, 0, accuracy: 0.001)
        XCTAssertEqual(bounds.height, 32, accuracy: 0.001)
    }

    /// The open state asks for the full window; the reveal must not spill past it.
    func testRevealClampsToTheRectItFills() {
        let shape = NotchRevealShape(revealWidth: 2_000, revealHeight: 2_000, bottomRadius: 20)

        let bounds = shape.path(in: window).boundingRect

        XCTAssertEqual(bounds.width, window.width, accuracy: 0.001)
        XCTAssertEqual(bounds.height, window.height, accuracy: 0.001)
    }

    /// Spring overshoot can momentarily ask for a radius bigger than the
    /// revealed rect, or a negative size. Neither may produce a broken path.
    func testDegenerateSizesProduceAnEmptyOrValidPath() {
        let tiny = NotchRevealShape(revealWidth: 10, revealHeight: 4, bottomRadius: 40)
        let tinyBounds = tiny.path(in: window).boundingRect
        XCTAssertLessThanOrEqual(tinyBounds.width, 10.001)
        XCTAssertLessThanOrEqual(tinyBounds.height, 4.001)

        let negative = NotchRevealShape(revealWidth: -5, revealHeight: -5, bottomRadius: 8)
        XCTAssertTrue(negative.path(in: window).boundingRect.isEmpty)
    }

    func testAnimatableDataRoundTrips() {
        var shape = NotchRevealShape(revealWidth: 1, revealHeight: 2, bottomRadius: 3)

        shape.animatableData = AnimatablePair(AnimatablePair(100, 50), 12)

        XCTAssertEqual(shape.revealWidth, 100)
        XCTAssertEqual(shape.revealHeight, 50)
        XCTAssertEqual(shape.bottomRadius, 12)
    }

    /// The outline indicators must receive the same interpolated values as the
    /// reveal shape, or they visibly separate from the notch mid-animation.
    func testOutlineGeometryInterpolatesLikeTheRevealShape() {
        var geometry = AnimatedNotchGeometry(width: 180, height: 32, radius: 8) { _, _, _ in EmptyView() }
        var reveal = NotchRevealShape(revealWidth: 180, revealHeight: 32, bottomRadius: 8)
        let midway = AnimatablePair(AnimatablePair(CGFloat(220), CGFloat(39)), CGFloat(10))

        geometry.animatableData = midway
        reveal.animatableData = midway

        XCTAssertEqual(geometry.width, reveal.revealWidth)
        XCTAssertEqual(geometry.height, reveal.revealHeight)
        XCTAssertEqual(geometry.radius, reveal.bottomRadius)
    }

    // MARK: - Nook width

    func testNookWidthSumsWidgetsGapsAndPadding() {
        let width = WidgetRegistry.nookWidth(widgetWidths: [192, 96, 288], minWidth: 260, spacing: 8, padding: 10)

        // 576 of widgets + 2 gaps of 8 + 10 padding each side
        XCTAssertEqual(width, 612)
    }

    func testNookWidthNeverNarrowerThanTheNotchMinimum() {
        XCTAssertEqual(WidgetRegistry.nookWidth(widgetWidths: [], minWidth: 260, spacing: 8, padding: 10), 260)
        XCTAssertEqual(WidgetRegistry.nookWidth(widgetWidths: [96], minWidth: 260, spacing: 8, padding: 10), 260)
    }
}
