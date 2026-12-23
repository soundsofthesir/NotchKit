import SwiftUI

struct ClaudeUsageView: View {

    @Environment(ClaudeUsageManager.self) private var manager
    @AppStorage(ClaudeUsageDefaults.redThreshold) private var redThresholdPercent: Double = 85

    private var fraction: Double { manager.usageFraction }
    private var isCritical: Bool { fraction >= redThresholdPercent / 100 }
    private var accent: Color { isCritical ? .red : .orange }

    var body: some View {
        if !manager.isAvailable {
            VStack(spacing: 4) {
                Image(systemName: "sparkles")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.3))
                Text("Waiting for a Claude\nCode session")
                    .font(.system(size: 8))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.4))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 9))
                        .foregroundStyle(accent.opacity(0.9))
                    Text("Claude")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                    Spacer()
                    Text("\(Int(fraction * 100))%")
                        .font(.system(size: 13, weight: .semibold).monospacedDigit())
                        .foregroundStyle(accent)
                        .opacity(manager.isStale ? 0.5 : 1.0)
                }

                // Drain bar: full at 0% usage, empties as the window fills.
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(.white.opacity(0.10))
                        Capsule()
                            .fill(accent.opacity(manager.isStale ? 0.4 : 0.85))
                            .frame(width: max(3, proxy.size.width * (1 - min(fraction, 1))))
                    }
                }
                .frame(height: 4)
                .animation(.easeOut(duration: 0.4), value: fraction)

                HStack {
                    if manager.isStale {
                        Text("No active session")
                            .font(.system(size: 7.5))
                            .foregroundStyle(.white.opacity(0.3))
                    } else if let sevenDay = manager.snapshot.sevenDayPercent {
                        Text("7d: \(Int(sevenDay))%")
                            .font(.system(size: 7.5).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.35))
                    }
                    Spacer()
                    Text("5h window")
                        .font(.system(size: 7.5))
                        .foregroundStyle(.white.opacity(0.25))
                }

                if manager.timeUntilReset != nil {
                    resetRow
                }
            }
            .padding(8)
        }
    }

    // MARK: - Reset Countdown

    /// Fills left to right as the 5-hour window progresses -- full and about
    /// to flip back to empty right as usage resets toward 0.
    private var resetRow: some View {
        VStack(alignment: .leading, spacing: 3) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.white.opacity(0.08))
                    Capsule()
                        .fill(Color.blue.opacity(0.6))
                        .frame(width: max(3, proxy.size.width * manager.resetProgress))
                }
            }
            .frame(height: 3)
            .animation(.linear(duration: 1), value: manager.resetProgress)

            Text(resetLabel)
                .font(.system(size: 7.5).monospacedDigit())
                .foregroundStyle(.white.opacity(0.35))
        }
    }

    private var resetLabel: String {
        guard let remaining = manager.timeUntilReset else { return "" }
        guard remaining > 0 else { return "Resetting…" }

        let totalMinutes = Int(remaining) / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        let formatted = hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
        return "Resets in \(formatted)"
    }
}
