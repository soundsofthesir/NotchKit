import SwiftUI

struct USBCCableView: View {

    @Environment(USBCCableManager.self) private var manager

    var body: some View {
        if manager.ports.isEmpty {
            EmptyPortsView(isSupported: manager.isSupported)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(manager.ports) { port in
                        PortCard(port: port)
                    }

                    if manager.connectedPorts.contains(where: { $0.linkClass != .powerOnly }) {
                        Text("Negotiated link — cable may support more")
                            .font(.system(size: 7))
                            .foregroundStyle(.white.opacity(0.25))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 2)
                    }
                }
                .padding(6)
            }
        }
    }
}

// MARK: - Port Card

private struct PortCard: View {

    let port: USBCPortInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            header

            if port.isConnected {
                if port.linkClass.hasRate {
                    detailRow(
                        icon: "speedometer",
                        // The `≥` is load-bearing: this is the rate the link
                        // negotiated, and the cable may be rated far higher.
                        text: port.linkClass == .powerOnly
                            ? "No data lanes"
                            : "≥ \(port.linkClass.rate)"
                    )
                }

                if let power = port.power {
                    detailRow(icon: "bolt.fill", text: power.summary, tint: .green)
                    if let name = power.adapterName {
                        detailRow(icon: "powerplug", text: name)
                    }
                }

                // The current rating is a property of the cable itself, so it is
                // worth its own row whether or not power is flowing right now.
                if let amps = port.ratedAmps {
                    detailRow(icon: "bolt", text: String(format: "%.0f A cable", amps))
                }

                if !port.badges.isEmpty {
                    badgeRow
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetCard(isActive: port.isConnected)
    }

    private var header: some View {
        HStack(spacing: 5) {
            Image(systemName: port.linkClass.symbol)
                .font(.system(size: 10))
                .foregroundStyle(tint)
                .frame(width: 12)

            Text(port.linkClass.title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(port.isConnected ? 0.9 : 0.35))
                .lineLimit(1)

            Spacer(minLength: 2)

            Text("C\(port.portNumber)")
                .font(.system(size: 8, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.3))
        }
    }

    private var badgeRow: some View {
        // Badges wrap rather than truncate — a Thunderbolt cable can legitimately
        // carry all four at once and the widget is only ~192pt wide.
        FlowLayout(spacing: 3) {
            ForEach(port.badges, id: \.self) { badge in
                Text(badge)
                    .font(.system(size: 7, weight: .medium))
                    .foregroundStyle(tint.opacity(0.9))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(
                        Capsule().fill(tint.opacity(0.15))
                    )
            }
        }
    }

    private func detailRow(icon: String, text: String, tint: Color = .white) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 7))
                .foregroundStyle(.white.opacity(0.3))
                .frame(width: 10)
            Text(text)
                .font(.system(size: 8, design: .monospaced))
                .foregroundStyle(tint.opacity(tint == .white ? 0.6 : 0.7))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
        }
    }

    private var tint: Color {
        switch port.linkClass {
        case .empty:       .white.opacity(0.25)
        case .powerOnly:   .yellow
        case .usb2:        .white
        case .superSpeed:  .blue
        case .thunderbolt: .purple
        }
    }
}

// MARK: - Empty State

private struct EmptyPortsView: View {

    let isSupported: Bool

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: isSupported ? "cable.connector" : "exclamationmark.triangle")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text(isSupported ? "Reading ports…" : "No USB-C ports found")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(8)
    }
}

// MARK: - Flow Layout

/// Wraps badges onto as many lines as they need. `HStack` would clip them and
/// `LazyVGrid` would force a fixed column count, neither of which suits labels
/// of wildly different widths ("Active" vs "DisplayPort").
private struct FlowLayout: Layout {

    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let rows = layout(subviews: subviews, maxWidth: maxWidth)
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: maxWidth == .infinity ? rows.map(\.width).max() ?? 0 : maxWidth,
                      height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = layout(subviews: subviews, maxWidth: bounds.width)
        var y = bounds.minY

        for row in rows {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(size)
                )
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func layout(subviews: Subviews, maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()

        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width

            if needed > maxWidth, !current.indices.isEmpty {
                rows.append(current)
                current = Row()
                current.indices = [index]
                current.width = size.width
                current.height = size.height
            } else {
                current.indices.append(index)
                current.width = needed
                current.height = max(current.height, size.height)
            }
        }

        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}
