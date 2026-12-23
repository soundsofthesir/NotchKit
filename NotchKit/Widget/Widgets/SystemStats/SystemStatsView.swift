import SwiftUI

struct SystemStatsView: View {

    @Environment(SystemStatsManager.self) private var stats

    var body: some View {
        VStack(spacing: 6) {
            statRow(
                label: "CPU",
                value: "\(Int(stats.cpuUsage * 100))%",
                fraction: stats.cpuUsage,
                color: cpuColor,
                history: stats.cpuHistory
            )

            statRow(
                label: "RAM",
                value: String(format: "%.1f/%.0fGB", stats.memoryUsedGB, stats.memoryTotalGB),
                fraction: stats.memoryUsed,
                color: memColor,
                history: stats.memHistory
            )

            statRow(
                label: "Disk",
                value: String(format: "%.0f/%.0fGB", stats.diskUsedGB, stats.diskTotalGB),
                fraction: stats.diskUsed,
                color: diskColor,
                history: nil
            )
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func statRow(label: String, value: String, fraction: Double, color: Color, history: [Double]?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.4))
                Spacer()
                Text(value)
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.7))
            }

            // Sparkline or bar
            if let history, history.count > 2 {
                SparklineView(data: history, color: color)
                    .frame(height: 16)
            } else {
                // Simple progress bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.1))
                        Capsule().fill(color.opacity(0.7))
                            .frame(width: geo.size.width * fraction)
                    }
                }
                .frame(height: 4)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label) usage, \(value)")
        .accessibilityValue("\(Int(fraction * 100)) percent")
    }

    private var cpuColor: Color {
        switch stats.cpuUsage {
        case 0..<0.5: .green
        case 0.5..<0.8: .yellow
        default: .red
        }
    }

    private var memColor: Color {
        switch stats.memoryUsed {
        case 0..<0.6: .blue
        case 0.6..<0.85: .yellow
        default: .red
        }
    }

    private var diskColor: Color {
        stats.diskUsed > 0.9 ? .red : .gray
    }
}

/// Mini sparkline chart.
struct SparklineView: View {

    let data: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let maxVal = max(data.max() ?? 1, 0.01)
            let stepX = geo.size.width / CGFloat(max(data.count - 1, 1))
            let height = geo.size.height

            Path { path in
                for (i, value) in data.enumerated() {
                    let x = CGFloat(i) * stepX
                    let y = height - (CGFloat(value / maxVal) * height)
                    if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(color.opacity(0.7), lineWidth: 1)

            // Fill under the line
            Path { path in
                for (i, value) in data.enumerated() {
                    let x = CGFloat(i) * stepX
                    let y = height - (CGFloat(value / maxVal) * height)
                    if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
                path.addLine(to: CGPoint(x: CGFloat(data.count - 1) * stepX, y: height))
                path.addLine(to: CGPoint(x: 0, y: height))
                path.closeSubpath()
            }
            .fill(color.opacity(0.15))
        }
    }
}
