import SwiftUI

/// Claude Code usage line that wraps around the notch outline.
///
/// Inverse of the charging line's semantics: the line shows *remaining*
/// budget, so it is full at 0% usage and drains as the rolling-window usage
/// climbs. Past the user's red threshold the line turns red and breathes to
/// flag that the limit is close.
struct ClaudeUsageIndicatorView: View {

    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let cornerRadius: CGFloat
    /// 0.0–1.0+ fraction of the usage budget consumed.
    let usageFraction: Double
    /// 0.0–1.0 fraction at which the line goes red.
    let redThreshold: Double

    @State private var opacity: Double = 0

    private var isCritical: Bool { usageFraction >= redThreshold }

    /// Remaining budget drawn as the filled portion of the outline.
    private var fillFraction: Double {
        max(0.02, min(1.0, 1.0 - usageFraction))
    }

    private var lineColor: Color {
        isCritical ? .red : .orange
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: isCritical ? nil : 0.5)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate

            Canvas { context, size in
                let centerX = size.width / 2
                let originY = (size.height - notchHeight) / 2

                let path = NotchOutline.uPath(
                    centerX: centerX, originY: originY,
                    width: notchWidth, height: notchHeight,
                    radius: cornerRadius
                )

                // Critical state breathes the whole line; normal state is static.
                let breathe = isCritical ? (sin(time * 2.5) * 0.5 + 0.5) : 0
                let baseOpacity = 0.65 + breathe * 0.3

                // ── Faint full track (so the drained portion reads as "used") ──
                context.stroke(
                    path,
                    with: .color(lineColor.opacity(0.12)),
                    lineWidth: 2.0
                )

                let trimmedPath = path.trimmedPath(from: 0, to: fillFraction)

                // ── Soft bloom behind the line ──
                var glowCtx = context
                glowCtx.addFilter(.blur(radius: 10))
                glowCtx.stroke(
                    trimmedPath,
                    with: .color(lineColor.opacity(0.30 + breathe * 0.2)),
                    lineWidth: 10
                )

                // ── Remaining-budget line ──
                context.stroke(
                    trimmedPath,
                    with: .color(lineColor.opacity(baseOpacity)),
                    lineWidth: 2.0
                )

                // ── Tip dot at the drain point ──
                if fillFraction < 1.0 {
                    let tipPhase = sin(time * 2.0) * 0.5 + 0.5
                    let tipSize: CGFloat = 0.008
                    let tipPath = path.trimmedPath(
                        from: max(0, fillFraction - tipSize),
                        to: fillFraction
                    )

                    context.stroke(
                        tipPath,
                        with: .color(lineColor.opacity(0.6 + tipPhase * 0.4)),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )

                    var tipGlow = context
                    tipGlow.addFilter(.blur(radius: 10))
                    tipGlow.stroke(
                        tipPath,
                        with: .color(lineColor.opacity(0.3 + tipPhase * 0.2)),
                        lineWidth: 10
                    )
                }
            }
        }
        .compositingGroup()
        .opacity(opacity)
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeIn(duration: 0.6)) { opacity = 1.0 }
        }
    }
}
