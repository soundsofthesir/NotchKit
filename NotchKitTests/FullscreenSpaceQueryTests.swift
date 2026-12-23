import XCTest
@testable import NotchKit

final class FullscreenSpaceQueryTests: XCTestCase {

    private let desktop: UInt64 = 10
    private let fullscreen: UInt64 = 20

    private func query(
        active: UInt64 = FullscreenSpaceQuery.noSpace,
        perDisplay: [CGDirectDisplayID: UInt64] = [:]
    ) -> FullscreenSpaceQuery {
        FullscreenSpaceQuery(
            activeSpace: { active },
            currentSpace: { perDisplay[$0] ?? FullscreenSpaceQuery.noSpace },
            spaceType: { [fullscreen] in $0 == fullscreen ? FullscreenSpaceQuery.fullscreenType : 0 }
        )
    }

    func testSeparateSpacesReportOnlyTheFullscreenDisplay() {
        let sut = query(perDisplay: [1: fullscreen, 2: desktop])
        XCTAssertEqual(sut.fullscreenDisplays(among: [1, 2], separateSpaces: true), [1])
    }

    func testSharedFullscreenSpaceCoversEveryDisplay() {
        let sut = query(active: fullscreen)
        XCTAssertEqual(sut.fullscreenDisplays(among: [1, 2], separateSpaces: false), [1, 2])
    }

    func testSharedDesktopCoversNothing() {
        let sut = query(active: desktop)
        XCTAssertEqual(sut.fullscreenDisplays(among: [1, 2], separateSpaces: false), [])
    }

    func testDisplayWithoutASpaceIsSkipped() {
        let sut = query(perDisplay: [2: fullscreen])
        XCTAssertEqual(sut.fullscreenDisplays(among: [1, 2], separateSpaces: true), [2])
    }

    /// Nil makes the monitor fall back to its window-list check.
    func testNoAnswerIsNil() {
        XCTAssertNil(query().fullscreenDisplays(among: [1, 2], separateSpaces: true))
        XCTAssertNil(query().fullscreenDisplays(among: [1, 2], separateSpaces: false))
    }

    @MainActor
    func testLiveQueryAnswersOnThisMac() throws {
        let live = try XCTUnwrap(FullscreenSpaceQuery.live)
        let ids = NSScreen.screens.map(\.displayID)
        try XCTSkipIf(ids.isEmpty, "No display attached")
        XCTAssertNotNil(live.fullscreenDisplays(among: ids, separateSpaces: NSScreen.screensHaveSeparateSpaces))
    }
}
