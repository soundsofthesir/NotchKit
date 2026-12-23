import SwiftUI

/// Full-size native view for the auto-hotspot daemon.
struct HotspotView: View {

    @Environment(HotspotManager.self) private var manager

    var body: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 4)

            // Icon
            ZStack {
                if manager.isToggling {
                    ProgressView()
                        .scaleEffect(0.7)
                        .frame(width: 32, height: 32)
                } else {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 24))
                        .foregroundStyle(manager.isActive ? .green.opacity(0.8) : .white.opacity(0.3))
                }
            }

            // Title
            Text("Hotspot")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))

            Text(statusText)
                .font(.system(size: 9))
                .foregroundStyle(manager.isActive ? .green.opacity(0.7) : .white.opacity(0.4))

            // SSID
            if !manager.detectedSSID.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "iphone")
                        .font(.system(size: 9))
                    Text(manager.detectedSSID)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                }
                .foregroundStyle(.white.opacity(0.6))
            } else if !manager.ssid.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "iphone")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.3))
                    Text(manager.ssid)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.3))
                }
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 9))
                    Text("SSID not set")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(.orange.opacity(0.8))
            }

            // Last activity
            if !manager.lastActivity.isEmpty {
                Text(manager.lastActivity)
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.25))
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            // Toggle button
            if !manager.ssid.isEmpty {
                Button {
                    manager.toggle()
                } label: {
                    Text(manager.isActive ? "Stop" : "Start")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(manager.isActive ? .white.opacity(0.6) : .green.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(manager.isActive ? .white.opacity(0.06) : .green.opacity(0.15))
                        )
                }
                .buttonStyle(.plain)
                .disabled(manager.isToggling)
                .padding(.horizontal, 8)
                .padding(.bottom, 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var statusText: String {
        manager.isActive ? "Active" : "Inactive"
    }
}
