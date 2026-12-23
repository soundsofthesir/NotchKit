import SwiftUI

/// Green charging indicator that wraps around the notch outline.
/// A static green line shows battery level (% of the U-shaped path filled),
/// with bright pulses travelling along it to indicate active charging.
struct ChargingIndicatorView: View {

    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let cornerRadius: CGFloat
    let batteryLevel: Double  // 0.0–1.0

    /// Full cycle: pulse sweeps then pauses for the remainder of the interval.
    @AppStorage("chargingPulseInterval") private var pulseInterval: Double = 3.0
    @AppStorage("chargingPulseSweepSpeed") private var pulseSweepDuration: Double = 1.5

    @State private var opacity: Double = 0

    var body: some View {
        // Capped at 30 fps: this runs for as long as the Mac is charging, and
        // uncapped it redrew three blur passes at up to 120 Hz on ProMotion.
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate

            Canvas { context, size in
                let centerX = size.width / 2
                let originY = (size.height - notchHeight) / 2

                let path = NotchOutline.uPath(
                    centerX: centerX, originY: originY,
                    width: notchWidth, height: notchHeight,
                    radius: cornerRadius
                )

                let fillFraction = max(0.02, min(1.0, batteryLevel))

                // ── Base glow (soft green bloom behind the line) ──
                let trimmedPath = path.trimmedPath(from: 0, to: fillFraction)

                var glowCtx = context
                glowCtx.addFilter(.blur(radius: 10))
                glowCtx.stroke(
                    trimmedPath,
                    with: .color(Color.green.opacity(0.35)),
                    lineWidth: 10
                )

                // ── Static green line (battery level) ──
                context.stroke(
                    trimmedPath,
                    with: .color(Color.green.opacity(0.7)),
                    lineWidth: 2.0
                )

                // ── Single travelling pulse (fast sweep, then pause) ──
                let cycleTime = time.truncatingRemainder(dividingBy: pulseInterval)
                let sweepFraction = pulseSweepDuration / pulseInterval  // portion of cycle spent moving
                let rawPhase = min(cycleTime / pulseSweepDuration, 1.0)  // 0→1 during sweep, clamped at 1 during pause

                let pulsePosition = rawPhase * fillFraction
                // Hide pulse during the pause portion
                let pulseVisible = cycleTime < pulseSweepDuration
                let pulseWidth: CGFloat = 0.06

                let pulseStart = max(0, pulsePosition - pulseWidth / 2)
                let pulseEnd = min(fillFraction, pulsePosition + pulseWidth / 2)

                if pulseEnd > pulseStart && pulseVisible {
                    let pulsePath = path.trimmedPath(from: pulseStart, to: pulseEnd)

                    // Bright core
                    context.stroke(
                        pulsePath,
                        with: .color(Color.green.opacity(0.9)),
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                    )

                    // Bloom
                    var pulseGlow = context
                    pulseGlow.addFilter(.blur(radius: 6))
                    pulseGlow.stroke(
                        pulsePath,
                        with: .color(Color.green.opacity(0.5)),
                        lineWidth: 8
                    )
                }

                // ── Tip glow (bright dot at the end of the filled portion) ──
                if fillFraction < 1.0 {
                    let tipPhase = sin(time * 2.0) * 0.5 + 0.5  // gentle breathe
                    let tipSize: CGFloat = 0.008
                    let tipPath = path.trimmedPath(
                        from: max(0, fillFraction - tipSize),
                        to: fillFraction
                    )

                    context.stroke(
                        tipPath,
                        with: .color(Color.green.opacity(0.6 + tipPhase * 0.4)),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )

                    var tipGlow = context
                    tipGlow.addFilter(.blur(radius: 10))
                    tipGlow.stroke(
                        tipPath,
                        with: .color(Color.green.opacity(0.3 + tipPhase * 0.2)),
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
