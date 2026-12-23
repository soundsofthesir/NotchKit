import AppKit

extension NSEvent {

    /// Whether this scroll event comes from a line-based (non-precise) device
    /// such as a regular mouse scroll wheel, rather than a trackpad or Magic Mouse.
    var isMouseWheelScroll: Bool {
        type == .scrollWheel && !hasPreciseScrollingDeltas
    }

    /// Returns a copy with the vertical scroll axis moved to horizontal.
    /// Lets a regular mouse scroll wheel drive the nook's horizontal scroller.
    func convertedToHorizontalScroll() -> NSEvent? {
        guard let cg = cgEvent?.copy() else { return nil }

        let delta    = cg.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        let fixedPt  = cg.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
        let pointDt  = cg.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)

        cg.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: delta)
        cg.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: fixedPt)
        cg.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: pointDt)

        cg.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: 0)
        cg.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: 0)
        cg.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: 0)

        return NSEvent(cgEvent: cg)
    }
}
