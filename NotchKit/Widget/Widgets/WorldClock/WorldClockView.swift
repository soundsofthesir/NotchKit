import SwiftUI

struct WorldClockView: View {

    @Environment(WorldClockManager.self) private var manager

    var body: some View {
        if manager.clocks.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "globe")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.3))
                Text("No time zones")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 6) {
                ForEach(manager.clocks) { clock in
                    VStack(spacing: 1) {
                        Text(clock.time)
                            .font(.system(size: 16, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.9))

                        HStack(spacing: 3) {
                            Text(clock.label)
                                .font(.system(size: 8))
                                .foregroundStyle(.white.opacity(0.4))
                                .lineLimit(1)
                            Text(clock.offset)
                                .font(.system(size: 7, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.25))
                        }
                    }
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
