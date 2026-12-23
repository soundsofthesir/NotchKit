import SwiftUI

/// Shared geometry for indicators that trace the notch outline.
enum NotchOutline {

    /// U-shaped outline matching the notch: left side → bottom-left arc →
    /// bottom edge → bottom-right arc → right side. No top edge. The path
    /// starts at the top-left, so `trimmedPath(from: 0, to: f)` fills
    /// clockwise from the top-left corner.
    static func uPath(
        centerX: CGFloat,
        originY: CGFloat,
        width: CGFloat,
        height: CGFloat,
        radius: CGFloat
    ) -> Path {
        let left = centerX - width / 2
        let right = centerX + width / 2
        let top = originY
        let bottom = originY + height
        let r = min(radius, width / 2, height)

        var path = Path()

        // Start at top-left
        path.move(to: CGPoint(x: left, y: top))

        // Left edge down
        path.addLine(to: CGPoint(x: left, y: bottom - r))

        // Bottom-left corner
        path.addArc(
            tangent1End: CGPoint(x: left, y: bottom),
            tangent2End: CGPoint(x: left + r, y: bottom),
            radius: r
        )

        // Bottom edge
        path.addLine(to: CGPoint(x: right - r, y: bottom))

        // Bottom-right corner
        path.addArc(
            tangent1End: CGPoint(x: right, y: bottom),
            tangent2End: CGPoint(x: right, y: bottom - r),
            radius: r
        )

        // Right edge up
        path.addLine(to: CGPoint(x: right, y: top))

        return path
    }
}
