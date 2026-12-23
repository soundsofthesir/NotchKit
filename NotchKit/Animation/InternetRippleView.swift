import SwiftUI

/// Animated red ripple rings that emanate outward from the notch edges
/// when internet connectivity is lost. Uses TimelineView + Canvas for
/// a single Metal-backed render pass at display refresh rate.
///
/// The rings trace a U-shape (sides + bottom, no top) that matches the
/// hardware notch geometry and expands gently outward.
struct InternetRippleView: View {

    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let cornerRadius: CGFloat

    @AppStorage("internetRippleRingCount") private var ringCount: Int = 3
    @AppStorage("internetRippleCycleDuration") private var cycleDuration: Double = 4.0
    @AppStorage("internetRippleMaxExpansion") private var maxExpansion: Double = 25

    @State private var opacity: Double = 0

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate

            Canvas { context, size in
                let centerX = size.width / 2
                // The overlay frame is larger than the notch. The notch sits centered.
                let originY = (size.height - notchHeight) / 2

                // ── Notch edge glow (slow, breathing pulse) ──
                let pulsePhase = sin(time * 1.2) * 0.5 + 0.5
                let edgeGlowOpacity = 0.2 + pulsePhase * 0.15
                let edgePath = notchOutlinePath(
                    centerX: centerX, originY: originY,
                    width: notchWidth, height: notchHeight,
                    radius: cornerRadius
                )

                var glowCtx = context
                glowCtx.addFilter(.blur(radius: 10))
                glowCtx.stroke(
                    edgePath,
                    with: .color(Color(red: 0.9, green: 0.12, blue: 0.1).opacity(edgeGlowOpacity)),
                    lineWidth: 8
                )
                context.stroke(
                    edgePath,
                    with: .color(Color(red: 1.0, green: 0.18, blue: 0.12).opacity(edgeGlowOpacity * 0.9)),
                    lineWidth: 1.0
                )

                // ── Expanding ripple rings ──
                for i in 0..<ringCount {
                    let stagger = Double(i) / Double(ringCount)
                    let rawPhase = (time / cycleDuration + stagger)
                        .truncatingRemainder(dividingBy: 1.0)

                    // Cinematic ease-out: rings decelerate as they travel
                    let easedPhase = 1.0 - pow(1.0 - rawPhase, 3.0)
                    let expansion = CGFloat(easedPhase) * CGFloat(maxExpansion)

                    // Opacity: slow fade across the ring's lifetime
                    let ringOpacity = pow(1.0 - rawPhase, 2.2) * 0.55
                    // Line gets thinner over distance
                    let lineWidth = max(0.3, 1.6 * (1.0 - CGFloat(rawPhase)))

                    // Expand outward: width grows both sides, height grows downward only
                    let ringWidth = notchWidth + expansion * 2
                    let ringHeight = notchHeight + expansion
                    // Corner radius tracks slightly — keep tight like the hardware notch
                    let ringRadius = cornerRadius + expansion * 0.15

                    let path = notchOutlinePath(
                        centerX: centerX,
                        originY: originY,
                        width: ringWidth,
                        height: ringHeight,
                        radius: ringRadius
                    )

                    // Glow (soft bloom behind the sharp line)
                    let bloom = 4.0 + expansion * 0.06
                    var ringGlow = context
                    ringGlow.addFilter(.blur(radius: bloom))
                    ringGlow.stroke(
                        path,
                        with: .color(Color(red: 0.9, green: 0.1, blue: 0.08).opacity(ringOpacity * 0.4)),
                        lineWidth: lineWidth + 6
                    )

                    // Sharp ring
                    context.stroke(
                        path,
                        with: .color(Color(red: 1.0, green: 0.2, blue: 0.15).opacity(ringOpacity)),
                        lineWidth: lineWidth
                    )
                }
            }
        }
        .compositingGroup()
        .opacity(opacity)
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeIn(duration: 0.8)) { opacity = 1.0 }
        }
    }

    // MARK: - Path

    /// Draws a U-shaped outline (left side → bottom-left arc → bottom edge →
    /// bottom-right arc → right side) anchored within the overlay coordinate space.
    /// The top edge is omitted since it's flush with the screen.
    private func notchOutlinePath(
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

        // Start at top-left of notch
        path.move(to: CGPoint(x: left, y: top))

        // Left edge — straight down
        path.addLine(to: CGPoint(x: left, y: bottom - r))

        // Bottom-left rounded corner
        path.addArc(
            tangent1End: CGPoint(x: left, y: bottom),
            tangent2End: CGPoint(x: left + r, y: bottom),
            radius: r
        )

        // Bottom edge
        path.addLine(to: CGPoint(x: right - r, y: bottom))

        // Bottom-right rounded corner
        path.addArc(
            tangent1End: CGPoint(x: right, y: bottom),
            tangent2End: CGPoint(x: right, y: bottom - r),
            radius: r
        )

        // Right edge — straight up
        path.addLine(to: CGPoint(x: right, y: top))

        return path
    }
}
