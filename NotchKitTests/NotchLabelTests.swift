import SwiftUI
import XCTest
@testable import NotchKit

final class NotchLabelFormatTests: XCTestCase {

    // MARK: - Template rendering

    func testRendersSingleToken() {
        let tokens = NotchLabelTokens(free: "23GB")
        XCTAssertEqual(NotchLabelFormat.render(template: "{free}", tokens: tokens), "23GB")
    }

    func testRendersTokenWithSurroundingText() {
        let tokens = NotchLabelTokens(free: "23GB", total: "512GB")
        XCTAssertEqual(
            NotchLabelFormat.render(template: "{free} free of {total}", tokens: tokens),
            "23GB free of 512GB"
        )
    }

    func testRendersRepeatedToken() {
        let tokens = NotchLabelTokens(percent: "95%")
        XCTAssertEqual(
            NotchLabelFormat.render(template: "{percent} / {percent}", tokens: tokens),
            "95% / 95%"
        )
    }

    func testLeavesUnknownTokenVerbatim() {
        let tokens = NotchLabelTokens(free: "23GB")
        XCTAssertEqual(
            NotchLabelFormat.render(template: "{free} {bogus}", tokens: tokens),
            "23GB {bogus}"
        )
    }

    func testLeavesTokenUnresolvedBySourceVerbatim() {
        // A CPU source resolves only {percent}; {free} must survive as typed so
        // the mistake is visible in the label.
        let tokens = NotchLabelTokens(percent: "12%")
        XCTAssertEqual(
            NotchLabelFormat.render(template: "{free} {percent}", tokens: tokens),
            "{free} 12%"
        )
    }

    func testRendersEmptyTemplateAsEmpty() {
        XCTAssertEqual(NotchLabelFormat.render(template: "", tokens: NotchLabelTokens(free: "23GB")), "")
    }

    func testRendersPlainTextUnchanged() {
        XCTAssertEqual(
            NotchLabelFormat.render(template: "Disk", tokens: NotchLabelTokens(free: "23GB")),
            "Disk"
        )
    }

    // MARK: - Byte formatting

    func testBytesHasNoSpaceBeforeUnit() {
        XCTAssertEqual(NotchLabelFormat.bytes(23_000_000_000), "23GB")
    }

    func testBytesDropsDecimalAtOrAboveTenUnits() {
        XCTAssertEqual(NotchLabelFormat.bytes(10_000_000_000), "10GB")
        XCTAssertEqual(NotchLabelFormat.bytes(512_000_000_000), "512GB")
    }

    func testBytesKeepsOneDecimalBelowTenUnits() {
        XCTAssertEqual(NotchLabelFormat.bytes(9_400_000_000), "9.4GB")
        XCTAssertEqual(NotchLabelFormat.bytes(1_400_000_000_000), "1.4TB")
    }

    func testBytesUsesDecimalUnitsMatchingFinder() {
        // 1000-based, not 1024-based: a 1024-based implementation would render
        // this as "0.9GB" and disagree with Finder by ~7%.
        XCTAssertEqual(NotchLabelFormat.bytes(1_000_000_000), "1.0GB")
    }

    func testBytesCrossesUnitBoundaries() {
        XCTAssertEqual(NotchLabelFormat.bytes(999), "999B")
        XCTAssertEqual(NotchLabelFormat.bytes(1_000), "1.0KB")
        XCTAssertEqual(NotchLabelFormat.bytes(512_000_000), "512MB")
    }

    func testBytesHandlesZeroAndNegative() {
        XCTAssertEqual(NotchLabelFormat.bytes(0), "0B")
        XCTAssertEqual(NotchLabelFormat.bytes(-1), "0B")
    }

    // MARK: - Percent formatting

    func testPercentRoundsToWholeNumber() {
        XCTAssertEqual(NotchLabelFormat.percent(fraction: 0.954), "95%")
        XCTAssertEqual(NotchLabelFormat.percent(fraction: 0.0), "0%")
        XCTAssertEqual(NotchLabelFormat.percent(fraction: 1.0), "100%")
    }

    func testPercentClampsOutOfRangeInput() {
        XCTAssertEqual(NotchLabelFormat.percent(fraction: 1.5), "100%")
        XCTAssertEqual(NotchLabelFormat.percent(fraction: -0.5), "0%")
        XCTAssertEqual(NotchLabelFormat.percent(fraction: .nan), "0%")
    }

    // MARK: - Uptime formatting

    func testUptimeFormats() {
        XCTAssertEqual(NotchLabelFormat.uptime(seconds: 3 * 86_400 + 4 * 3_600), "3d 4h")
        XCTAssertEqual(NotchLabelFormat.uptime(seconds: 4 * 3_600 + 12 * 60), "4h 12m")
        XCTAssertEqual(NotchLabelFormat.uptime(seconds: 12 * 60), "12m")
        XCTAssertEqual(NotchLabelFormat.uptime(seconds: 5), "<1m")
        XCTAssertEqual(NotchLabelFormat.uptime(seconds: -1), "0m")
    }
}

// MARK: - Persisted enum round-trips

final class NotchLabelSettingsTypeTests: XCTestCase {

    func testAnchorRoundTripsThroughRawValue() {
        for anchor in NotchLabelAnchor.allCases {
            XCTAssertEqual(NotchLabelAnchor.from(anchor.rawValue), anchor)
        }
    }

    func testAnchorFallsBackForUnknownRawValue() {
        XCTAssertEqual(NotchLabelAnchor.from("aboveNotch"), .rightOfNotch)
        XCTAssertEqual(NotchLabelAnchor.from(""), .rightOfNotch)
    }

    func testSourceRoundTripsThroughRawValue() {
        for source in NotchLabelSource.allCases {
            XCTAssertEqual(NotchLabelSource.from(source.rawValue), source)
        }
    }

    func testSourceFallsBackForUnknownRawValue() {
        XCTAssertEqual(NotchLabelSource.from("gpuTemperature"), .freeStorage)
    }

    func testWeightRoundTripsThroughRawValue() {
        for weight in NotchLabelWeight.allCases {
            XCTAssertEqual(NotchLabelWeight.from(weight.rawValue), weight)
        }
    }

    func testWeightFallsBackForUnknownRawValue() {
        XCTAssertEqual(NotchLabelWeight.from("ultraLight"), .semibold)
    }

    func testEveryDefaultTemplateUsesOnlyTokensItsSourceResolves() {
        for source in NotchLabelSource.allCases {
            let used = source.defaultTemplate
                .split(separator: "{")
                .compactMap { $0.split(separator: "}").first.map(String.init) }
            for token in used {
                XCTAssertTrue(
                    source.tokens.contains(token),
                    "\(source.rawValue) default template uses {\(token)} which it cannot resolve"
                )
            }
        }
    }

    func testOnlyStatsBackedSourcesRequireSystemStats() {
        XCTAssertTrue(NotchLabelSource.cpu.needsSystemStats)
        XCTAssertTrue(NotchLabelSource.memory.needsSystemStats)
        XCTAssertFalse(NotchLabelSource.freeStorage.needsSystemStats)
        XCTAssertFalse(NotchLabelSource.battery.needsSystemStats)
        XCTAssertFalse(NotchLabelSource.uptime.needsSystemStats)
    }
}

// MARK: - Disk reader

final class DiskSpaceReaderTests: XCTestCase {

    func testReadsBootVolume() {
        guard let space = DiskSpaceReader.read() else {
            return XCTFail("Boot volume should always report capacity")
        }
        XCTAssertGreaterThan(space.total, 0)
        XCTAssertGreaterThanOrEqual(space.free, 0)
        XCTAssertLessThanOrEqual(space.free, space.total)
        XCTAssertEqual(space.used, space.total - space.free)
        XCTAssertTrue((0...1).contains(space.usedFraction))
    }

    func testReturnsNilForNonexistentVolume() {
        XCTAssertNil(DiskSpaceReader.read(volume: URL(fileURLWithPath: "/nope/not/a/volume")))
    }
}

// MARK: - Color hex

final class ColorHexTests: XCTestCase {

    func testParsesWithAndWithoutHash() {
        XCTAssertNotNil(Color(hex: "#FFFFFF"))
        XCTAssertNotNil(Color(hex: "ffffff"))
    }

    func testRejectsMalformedHex() {
        XCTAssertNil(Color(hex: "#FFF"))
        XCTAssertNil(Color(hex: "nope"))
        XCTAssertNil(Color(hex: ""))
    }

    func testRoundTripsThroughHexString() {
        XCTAssertEqual(Color(hex: "#FFFFFF")?.hexString, "#FFFFFF")
        XCTAssertEqual(Color(hex: "#FF9500")?.hexString, "#FF9500")
        XCTAssertEqual(Color(hex: "#000000")?.hexString, "#000000")
    }

    func testFallsBackForMalformedHex() {
        XCTAssertEqual(Color.fromHex("nope", fallback: .white).hexString, "#FFFFFF")
    }
}

// MARK: - Rendering

/// Rasterises the label to prove the default styling actually paints something
/// visible. Guards against the class of regression where the label is present in
/// the hierarchy but invisible -- zero font size, zero opacity, a colour that
/// failed to parse and fell back to clear.
@MainActor
final class NotchLabelRenderTests: XCTestCase {

    private func render(
        text: String = "23GB",
        color: Color = .white,
        fontSize: Double = 13,
        shadowStrength: Double = 1.0
    ) throws -> NSBitmapImageRep {
        let view = NotchLabelText(
            text: text,
            fontSize: fontSize,
            weight: .semibold,
            color: color,
            shadowStrength: shadowStrength,
            monospacedDigits: true
        )
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let cgImage = try XCTUnwrap(renderer.cgImage, "label produced no image")
        return NSBitmapImageRep(cgImage: cgImage)
    }

    /// Every pixel whose alpha clears `minAlpha`, in device RGB.
    private func opaquePixels(in rep: NSBitmapImageRep, minAlpha: CGFloat = 0.9) -> [NSColor] {
        var found: [NSColor] = []
        for x in 0..<rep.pixelsWide {
            for y in 0..<rep.pixelsHigh {
                guard let raw = rep.colorAt(x: x, y: y),
                      let color = raw.usingColorSpace(.deviceRGB),
                      color.alphaComponent >= minAlpha else { continue }
                found.append(color)
            }
        }
        return found
    }

    func testDefaultStylingPaintsVisibleWhiteText() throws {
        let rep = try render()
        XCTAssertGreaterThan(rep.pixelsWide, 0)
        XCTAssertGreaterThan(rep.pixelsHigh, 0)

        let white = opaquePixels(in: rep).filter {
            $0.redComponent > 0.9 && $0.greenComponent > 0.9 && $0.blueComponent > 0.9
        }
        XCTAssertFalse(white.isEmpty, "default styling should paint opaque white glyphs")
    }

    func testCustomColourReachesTheRender() throws {
        let red = try XCTUnwrap(Color(hex: "#FF0000"))
        let rep = try render(color: red)

        let reddish = opaquePixels(in: rep).filter {
            $0.redComponent > 0.8 && $0.greenComponent < 0.3 && $0.blueComponent < 0.3
        }
        XCTAssertFalse(reddish.isEmpty, "a red label should paint red glyphs")
    }

    func testLargerFontProducesLargerRender() throws {
        let small = try render(fontSize: 10)
        let large = try render(fontSize: 26)
        XCTAssertGreaterThan(large.pixelsWide, small.pixelsWide)
        XCTAssertGreaterThan(large.pixelsHigh, small.pixelsHigh)
    }

    func testShadowAddsPixelsBeyondTheGlyphs() throws {
        // The drop shadow is what keeps white text legible on a light wallpaper,
        // so its absence is a real regression rather than a cosmetic one.
        let withShadow = try render(shadowStrength: 1.0)
        let withoutShadow = try render(shadowStrength: 0)

        let shadowed = opaquePixels(in: withShadow, minAlpha: 0.05).count
        let flat = opaquePixels(in: withoutShadow, minAlpha: 0.05).count
        XCTAssertGreaterThan(shadowed, flat, "shadow should paint pixels the flat label does not")
    }
}
