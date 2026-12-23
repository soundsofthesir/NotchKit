import SwiftUI

struct FocusView: View {

    @Environment(FocusManager.self) private var manager

    var body: some View {
        VStack(spacing: 8) {
            // Current status
            VStack(spacing: 4) {
                Image(systemName: manager.isDNDActive ? "moon.fill" : "moon")
                    .font(.system(size: 20))
                    .foregroundStyle(manager.isDNDActive ? .purple.opacity(0.8) : .white.opacity(0.3))

                Text(manager.currentFocus)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
            }

            // Toggle button
            Button {
                manager.toggleDND()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: manager.isDNDActive ? "bell.slash.fill" : "bell.fill")
                        .font(.system(size: 9))
                    Text(manager.isDNDActive ? "Turn Off" : "Turn On")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(.white.opacity(0.6))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(manager.isDNDActive ? .purple.opacity(0.15) : .white.opacity(0.06))
                )
            }
            .buttonStyle(.plain)

            Spacer()

            Button { manager.openFocusSettings() } label: {
                HStack(spacing: 3) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 7))
                    Text("Focus Settings")
                        .font(.system(size: 8))
                }
                .foregroundStyle(.white.opacity(0.3))
            }
            .buttonStyle(.plain)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
