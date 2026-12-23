import SwiftUI

/// A single Toolbox tool rendered as a compact card with toggle.
/// Shared by ProxyTools, Tailscale, and Hotspot widgets.
struct ToolCardView: View {

    @Bindable var tool: ToolRuntime

    var body: some View {
        HStack(spacing: 8) {
            // Icon
            ZStack {
                if tool.isToggling {
                    ProgressView()
                        .scaleEffect(0.5)
                        .frame(width: 20, height: 20)
                } else {
                    Image(systemName: tool.manifest.icon)
                        .font(.system(size: 12))
                        .foregroundStyle(tool.isActive ? .white : .white.opacity(0.4))
                        .frame(width: 20, height: 20)
                }
            }

            // Name + status info
            VStack(alignment: .leading, spacing: 1) {
                Text(tool.manifest.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(tool.isInstalled ? 0.9 : 0.4))
                    .lineLimit(1)

                // Display rules
                if let display = tool.manifest.display {
                    ForEach(Array(display.enumerated()), id: \.offset) { _, rule in
                        if tool.shouldShow(rule: rule) {
                            HStack(spacing: 3) {
                                if let icon = rule.icon {
                                    Image(systemName: icon)
                                        .font(.system(size: 7))
                                }
                                Text(tool.renderText(rule.text))
                                    .font(.system(size: 8))
                            }
                            .foregroundStyle(.white.opacity(0.35))
                            .lineLimit(1)
                        }
                    }
                } else if !tool.isInstalled {
                    Text("Not installed")
                        .font(.system(size: 8))
                        .foregroundStyle(.red.opacity(0.5))
                }
            }

            Spacer()

            // Toggle
            if tool.manifest.toggle != nil && tool.isInstalled {
                Toggle("", isOn: Binding(
                    get: { tool.isActive },
                    set: { _ in tool.toggle() }
                ))
                .toggleStyle(.switch)
                .scaleEffect(0.6)
                .frame(width: 36)
                .disabled(tool.isToggling)
            }
        }
        .widgetCard(isActive: tool.isActive)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(tool.manifest.name), \(tool.isActive ? "active" : "inactive")")
    }
}
