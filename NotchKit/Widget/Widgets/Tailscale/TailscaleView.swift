import SwiftUI

/// Renders the Tailscale Toolbox plugin as a full-size status card.
struct TailscaleView: View {

    @Environment(ToolboxManager.self) private var manager

    private var tool: ToolRuntime? {
        manager.tools(matching: ToolboxManager.tailscaleToolIDs).first
    }

    var body: some View {
        if let tool {
            VStack(spacing: 8) {
                Spacer(minLength: 4)

                // Status icon
                ZStack {
                    if tool.isToggling {
                        ProgressView()
                            .scaleEffect(0.7)
                            .frame(width: 32, height: 32)
                    } else {
                        Image(systemName: "network")
                            .font(.system(size: 24))
                            .foregroundStyle(tool.isActive ? .green.opacity(0.8) : .white.opacity(0.3))
                    }
                }

                // Name + status
                Text("Tailscale")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))

                Text(tool.isActive ? "Connected" : tool.isInstalled ? "Disconnected" : "Not installed")
                    .font(.system(size: 9))
                    .foregroundStyle(tool.isActive ? .green.opacity(0.7) : .white.opacity(0.4))

                // Display rules (IP, exit node, etc.)
                if let display = tool.manifest.display {
                    ForEach(Array(display.enumerated()), id: \.offset) { _, rule in
                        if tool.shouldShow(rule: rule) {
                            HStack(spacing: 3) {
                                if let icon = rule.icon {
                                    Image(systemName: icon)
                                        .font(.system(size: 8))
                                }
                                Text(tool.renderText(rule.text))
                                    .font(.system(size: 9, design: .monospaced))
                            }
                            .foregroundStyle(.white.opacity(0.35))
                            .lineLimit(1)
                        }
                    }
                }

                Spacer(minLength: 4)

                // Toggle button
                if tool.manifest.toggle != nil && tool.isInstalled {
                    Button {
                        tool.toggle()
                    } label: {
                        Text(tool.isActive ? "Disconnect" : "Connect")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(tool.isActive ? .white.opacity(0.6) : .green.opacity(0.8))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(tool.isActive ? .white.opacity(0.06) : .green.opacity(0.15))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(tool.isToggling)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 6)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            emptyState
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "network")
                .font(.system(size: 24))
                .foregroundStyle(.white.opacity(0.3))
            Text("Tailscale")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.4))
            Text("Not found")
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.25))
            Text("Add a tailscale plugin to\nToolbox/plugins/")
                .font(.system(size: 8))
                .foregroundStyle(.white.opacity(0.2))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
