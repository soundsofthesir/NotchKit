import SwiftUI

/// A SwiftUI Shape that draws the notch outline -- a rounded rectangle
/// that visually matches the MacBook's camera housing cutout.
///
/// When the nook is closed, this shape exactly covers the hardware notch.
/// When expanded, it grows into a larger rounded rectangle for the dashboard.
struct NotchShape: Shape {

    var cornerRadius: CGFloat

    var animatableData: CGFloat {
        get { cornerRadius }
        set { cornerRadius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // The notch shape: a rounded rectangle anchored to the top-center of the rect.
        // The top edge is flat (flush with the screen top), bottom has rounded corners.
        Path(roundedRect: rect, cornerRadius: cornerRadius, style: .continuous)
    }
}

/// Clip shape with flat top edge and rounded bottom corners.
/// Mimics the real hardware notch: top is flush with screen edge,
/// bottom-left and bottom-right have rounded corners.
struct NotchClipShape: Shape {

    var bottomRadius: CGFloat

    var animatableData: CGFloat {
        get { bottomRadius }
        set { bottomRadius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()

        // Top-left corner: SQUARE (flush with screen top)
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))

        // Top edge: flat
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))

        // Right edge: straight down to bottom-right corner start
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottomRadius))

        // Bottom-right corner: rounded
        path.addArc(
            tangent1End: CGPoint(x: rect.maxX, y: rect.maxY),
            tangent2End: CGPoint(x: rect.maxX - bottomRadius, y: rect.maxY),
            radius: bottomRadius
        )

        // Bottom edge
        path.addLine(to: CGPoint(x: rect.minX + bottomRadius, y: rect.maxY))

        // Bottom-left corner: rounded
        path.addArc(
            tangent1End: CGPoint(x: rect.minX, y: rect.maxY),
            tangent2End: CGPoint(x: rect.minX, y: rect.maxY - bottomRadius),
            radius: bottomRadius
        )

        // Left edge: straight up
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))

        path.closeSubpath()
        return path
    }
}

/// A `NotchClipShape` of a given size, top-centred in whatever rect it fills.
///
/// Lets the nook animate how much of a fixed-size surface is revealed instead
/// of animating that surface's frame. Animating the frame re-ran layout for
/// every widget on every animation frame; animating this costs one path per
/// frame.
struct NotchRevealShape: Shape {

    var revealWidth: CGFloat
    var revealHeight: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(revealWidth, revealHeight), bottomRadius) }
        set {
            revealWidth = newValue.first.first
            revealHeight = newValue.first.second
            bottomRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let width = max(0, min(revealWidth, rect.width))
        let height = max(0, min(revealHeight, rect.height))
        let revealed = CGRect(x: rect.midX - width / 2, y: rect.minY, width: width, height: height)
        // Clamp so a spring overshoot can't ask for corners larger than the rect.
        let radius = max(0, min(bottomRadius, width / 2, height))
        return NotchClipShape(bottomRadius: radius).path(in: revealed)
    }
}

/// Hands its content notch geometry that is interpolated frame by frame, in
/// step with `NotchRevealShape`.
///
/// Views like the charging line draw into a Canvas from plain width/height/
/// radius values. SwiftUI can't interpolate those, so on hover they jumped to
/// the final size while the notch shape eased there -- the line visibly
/// separated from the notch. As an `Animatable` view this receives the same
/// in-between values the reveal shape does, on the same frames.
struct AnimatedNotchGeometry<Content: View>: View, Animatable {

    var width: CGFloat
    var height: CGFloat
    var radius: CGFloat
    let content: (_ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> Content

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(width, height), radius) }
        set {
            width = newValue.first.first
            height = newValue.first.second
            radius = newValue.second
        }
    }

    var body: some View {
        content(width, height, radius)
    }
}

/// Extended notch shape with "ears" -- the curved transitions on either side
/// of the notch that blend into the menu bar. Used for the closed/hover states.
struct NotchCutoutShape: Shape {

    var cornerRadius: CGFloat
    var earRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(cornerRadius, earRadius) }
        set {
            cornerRadius = newValue.first
            earRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()

        let topLeft = CGPoint(x: rect.minX, y: rect.minY)
        let topRight = CGPoint(x: rect.maxX, y: rect.minY)
        let bottomLeft = CGPoint(x: rect.minX, y: rect.maxY)
        let bottomRight = CGPoint(x: rect.maxX, y: rect.maxY)

        // Start at top-left (flush with screen top)
        path.move(to: topLeft)

        // Top edge (flat, along screen top)
        path.addLine(to: topRight)

        // Right side: top-right ear curve going down
        path.addLine(to: CGPoint(x: topRight.x, y: bottomRight.y - cornerRadius))

        // Bottom-right corner
        path.addArc(
            tangent1End: bottomRight,
            tangent2End: CGPoint(x: bottomRight.x - cornerRadius, y: bottomRight.y),
            radius: cornerRadius
        )

        // Bottom edge
        path.addLine(to: CGPoint(x: bottomLeft.x + cornerRadius, y: bottomLeft.y))

        // Bottom-left corner
        path.addArc(
            tangent1End: bottomLeft,
            tangent2End: CGPoint(x: bottomLeft.x, y: bottomLeft.y - cornerRadius),
            radius: cornerRadius
        )

        // Left side back to top
        path.addLine(to: topLeft)

        path.closeSubpath()
        return path
    }
}
