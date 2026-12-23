import SwiftUI

/// Tracks burst timing across view mount/unmount cycles so nook open/close
/// doesn't re-trigger the animation. Pinned to the wall clock.
private final class BurstClock: ObservableObject {
    static let shared = BurstClock()
    /// Last wall-clock time a burst was fired.
    var lastBurstTime: Date = .distantPast
}

/// Animated electric-blue ripple rings that burst outward from the notch edges
/// when the nosleep plugin is active. Fires a set of 3 rings on a clock-aligned
/// schedule, then goes idle. Uses TimelineView + Canvas for a single
/// Metal-backed render pass.
struct NoSleepRippleView: View {

    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let cornerRadius: CGFloat

    /// When true, loops continuously with a 2s gap instead of using the wall-clock schedule.
    var previewMode: Bool = false

    @AppStorage("nosleepRippleInterval") private var intervalMinutes: Int = 1
    @AppStorage("nosleepRippleRingCount") private var ringCount: Int = 2
    @AppStorage("nosleepRippleBurstDuration") private var burstDuration: Double = 5.0
    @AppStorage("nosleepRippleMaxExpansion") private var maxExpansion: Double = 45

    @State private var burstActive = false
    @State private var burstStart: Date = .distantPast
    @State private var burstTimer: Timer?

    private let clock = BurstClock.shared

    // Electric blue palette
    private let blueCore = Color(red: 0.05, green: 0.6, blue: 1.0)
    private let blueGlow = Color(red: 0.0, green: 0.45, blue: 0.95)
    private let blueBright = Color(red: 0.3, green: 0.75, blue: 1.0)

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                // In preview mode, derive burst timing from the wall clock directly
                // so there's zero delay — no dependency on @State round-trips.
                let elapsed: TimeInterval
                if previewMode {
                    let loopLength = burstDuration + 2.0
                    let cycleTime = timeline.date.timeIntervalSinceReferenceDate
                        .truncatingRemainder(dividingBy: loopLength)
                    guard cycleTime < burstDuration else { return }
                    elapsed = cycleTime
                } else {
                    guard burstActive else { return }
                    let e = timeline.date.timeIntervalSince(burstStart)
                    guard e >= 0, e < burstDuration else { return }
                    elapsed = e
                }

                let centerX = size.width / 2
                let originY = (size.height - notchHeight) / 2

                // Fade envelope — ramp down over the last 1.5s so the glow doesn't pop off
                let fadeOutStart = burstDuration - 1.5
                let fade: Double = elapsed < fadeOutStart ? 1.0 : max(0, 1.0 - (elapsed - fadeOutStart) / 1.5)

                // ── Edge glow (breathing pulse during burst) ──
                let pulsePhase = sin(elapsed * 2.0) * 0.5 + 0.5
                let edgeGlowOpacity = (0.25 + pulsePhase * 0.2) * fade
                let edgePath = notchOutlinePath(
                    centerX: centerX, originY: originY,
                    width: notchWidth, height: notchHeight,
                    radius: cornerRadius
                )

                var glowCtx = context
                glowCtx.addFilter(.blur(radius: 12))
                glowCtx.stroke(
                    edgePath,
                    with: .color(blueGlow.opacity(edgeGlowOpacity)),
                    lineWidth: 10
                )
                context.stroke(
                    edgePath,
                    with: .color(blueBright.opacity(edgeGlowOpacity * 0.9)),
                    lineWidth: 1.5
                )

                // ── Staggered burst rings ──
                for i in 0..<ringCount {
                    let staggerDelay = Double(i) * 0.5
                    let ringElapsed = elapsed - staggerDelay
                    guard ringElapsed > 0 else { continue }

                    let ringLife = burstDuration - staggerDelay
                    let rawPhase = min(ringElapsed / ringLife, 1.0)
                    let easedPhase = 1.0 - pow(1.0 - rawPhase, 3.0)
                    let expansion = CGFloat(easedPhase) * CGFloat(maxExpansion)

                    let ringOpacity = pow(1.0 - rawPhase, 2.0) * 0.7 * fade
                    let lineWidth = max(0.4, 2.0 * (1.0 - CGFloat(rawPhase)))

                    let ringWidth = notchWidth + expansion * 2
                    let ringHeight = notchHeight + expansion
                    let ringRadius = cornerRadius + expansion * 0.15

                    let path = notchOutlinePath(
                        centerX: centerX,
                        originY: originY,
                        width: ringWidth,
                        height: ringHeight,
                        radius: ringRadius
                    )

                    let bloom = 5.0 + expansion * 0.08
                    var ringGlow = context
                    ringGlow.addFilter(.blur(radius: bloom))
                    ringGlow.stroke(
                        path,
                        with: .color(blueGlow.opacity(ringOpacity * 0.5)),
                        lineWidth: lineWidth + 8
                    )

                    context.stroke(
                        path,
                        with: .color(blueCore.opacity(ringOpacity)),
                        lineWidth: lineWidth
                    )
                }
            }
        }
        .compositingGroup()
        .allowsHitTesting(false)
        .onAppear {
            if !previewMode { scheduleNextBurst() }
        }
        .onDisappear {
            burstTimer?.invalidate()
            burstTimer = nil
        }
        .onChange(of: intervalMinutes) { _, _ in
            if !previewMode { scheduleNextBurst() }
        }
    }

    // MARK: - Clock-Aligned Scheduling

    /// Schedules the next burst on the wall clock. If enough time has passed
    /// since the last burst, fires one now. Otherwise waits for the next
    /// aligned minute mark.
    private func scheduleNextBurst() {
        burstTimer?.invalidate()

        let intervalSeconds = TimeInterval(max(1, intervalMinutes)) * 60
        let now = Date().timeIntervalSince1970
        let lastFired = clock.lastBurstTime.timeIntervalSince1970

        // Next clock-aligned fire time (aligned to interval since epoch)
        let nextAligned = ceil(now / intervalSeconds) * intervalSeconds
        let delay = nextAligned - now

        // If we haven't fired in over one full interval, we're due — but don't
        // fire on every nook close. Only fire if the aligned time has passed
        // since the last burst.
        let alignedSinceLast = nextAligned - intervalSeconds
        if alignedSinceLast >= lastFired + intervalSeconds - 1 {
            // We missed at least one full interval — fire after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                fireBurst()
            }
        }

        // Schedule repeating timer starting at the next aligned minute
        burstTimer = Timer(fire: Date(timeIntervalSince1970: nextAligned),
                           interval: intervalSeconds,
                           repeats: true) { _ in
            fireBurst()
        }
        RunLoop.main.add(burstTimer!, forMode: .common)
    }

    private func fireBurst() {
        clock.lastBurstTime = Date()
        burstStart = Date()
        burstActive = true

        DispatchQueue.main.asyncAfter(deadline: .now() + burstDuration + 0.5) {
            burstActive = false
        }
    }

    // MARK: - Path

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
        path.move(to: CGPoint(x: left, y: top))
        path.addLine(to: CGPoint(x: left, y: bottom - r))
        path.addArc(
            tangent1End: CGPoint(x: left, y: bottom),
            tangent2End: CGPoint(x: left + r, y: bottom),
            radius: r
        )
        path.addLine(to: CGPoint(x: right - r, y: bottom))
        path.addArc(
            tangent1End: CGPoint(x: right, y: bottom),
            tangent2End: CGPoint(x: right, y: bottom - r),
            radius: r
        )
        path.addLine(to: CGPoint(x: right, y: top))
        return path
    }
}
