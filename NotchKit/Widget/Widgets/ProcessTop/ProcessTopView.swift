import SwiftUI

struct ProcessTopView: View {

    @Environment(ProcessTopManager.self) private var manager
    @State private var confirmKill: Int?

    var body: some View {
        if manager.isLoading && manager.processes.isEmpty {
            SkeletonView(rows: 6)
        } else {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 3) {
                ForEach(manager.processes) { proc in
                    HStack(spacing: 4) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(proc.name)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.white.opacity(0.8))
                                .lineLimit(1)

                            HStack(spacing: 4) {
                                Text(String(format: "%.1f%%", proc.cpu))
                                    .font(.system(size: 8, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(cpuColor(proc.cpu))
                                Text(String(format: "%.0fM", proc.memory))
                                    .font(.system(size: 7, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.3))
                            }
                        }

                        Spacer()

                        if confirmKill == proc.id {
                            Button("Kill") {
                                manager.killProcess(proc.id)
                                confirmKill = nil
                            }
                            .font(.system(size: 8, weight: .medium))
                            .foregroundStyle(.red)
                            .buttonStyle(.plain)
                        } else {
                            Button { confirmKill = proc.id } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 7))
                                    .foregroundStyle(.white.opacity(0.2))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .widgetCard()
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(proc.name), CPU \(String(format: "%.1f", proc.cpu)) percent, \(String(format: "%.0f", proc.memory)) megabytes")
                }
            }
            .padding(4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func cpuColor(_ cpu: Double) -> Color {
        if cpu > 50 { return .red.opacity(0.8) }
        if cpu > 20 { return .yellow.opacity(0.7) }
        return .green.opacity(0.6)
    }
}
