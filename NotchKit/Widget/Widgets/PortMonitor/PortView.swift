import SwiftUI

struct PortView: View {

    @Environment(PortManager.self) private var manager
    @State private var confirmKill: Int?

    var body: some View {
        if manager.ports.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "network")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.3))
                Text("No listening ports")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(manager.ports) { entry in
                        PortCardView(entry: entry, confirmKill: $confirmKill, manager: manager)
                    }
                }
                .padding(6)
            }
        }
    }
}

struct PortCardView: View {

    let entry: PortManager.ListeningPort
    @Binding var confirmKill: Int?
    let manager: PortManager

    var body: some View {
        HStack(spacing: 8) {
            Text("\(entry.port)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.8))
                .frame(width: 45, alignment: .trailing)

            VStack(alignment: .leading, spacing: 1) {
                Text(entry.processName)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)
                Text("PID \(entry.pid)")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.3))
            }

            Spacer()

            if confirmKill == entry.pid {
                HStack(spacing: 4) {
                    Button("Kill") {
                        manager.killProcess(entry.pid)
                        confirmKill = nil
                    }
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.red)
                    .buttonStyle(.plain)

                    Button("No") { confirmKill = nil }
                        .font(.system(size: 9))
                        .buttonStyle(.plain)
                }
            } else {
                Button { confirmKill = entry.pid } label: {
                    Image(systemName: "xmark.circle")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.3))
                }
                .buttonStyle(.plain)
            }
        }
        .widgetCard()
    }
}
