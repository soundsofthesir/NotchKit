import SwiftUI

struct DockerView: View {

    @Environment(DockerManager.self) private var manager

    var body: some View {
        if manager.isLoading {
            SkeletonView(rows: 4)
        } else if !manager.isDockerAvailable {
            WidgetErrorView(message: "Docker not running", systemImage: "shippingbox", onRetry: { manager.refresh() })
        } else if manager.containers.isEmpty {
            emptyState("No containers", subtitle: "docker run to get started")
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(manager.containers) { container in
                        DockerCardView(container: container, manager: manager)
                    }
                }
                .padding(6)
            }
        }
    }

    private func emptyState(_ title: String, subtitle: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "shippingbox")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
            Text(subtitle)
                .font(.system(size: 8))
                .foregroundStyle(.white.opacity(0.25))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct DockerCardView: View {

    let container: DockerManager.Container
    let manager: DockerManager

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(container.isRunning ? .green : .secondary)
                .frame(width: 6, height: 6)

            VStack(alignment: .leading, spacing: 1) {
                Text(container.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)

                Text(container.image)
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.35))
                    .lineLimit(1)

                if !container.ports.isEmpty {
                    Text(container.ports)
                        .font(.system(size: 7, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.25))
                        .lineLimit(1)
                }
            }

            Spacer()

            HStack(spacing: 4) {
                if container.isRunning {
                    Button { manager.stopContainer(container.id) } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                    .buttonStyle(.plain)

                    Button { manager.restartContainer(container.id) } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 8))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button { manager.startContainer(container.id) } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(.green.opacity(0.6))
                    }
                    .buttonStyle(.plain)

                    Button { manager.removeContainer(container.id) } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 8))
                            .foregroundStyle(.red.opacity(0.4))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .widgetCard(isActive: container.isRunning)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(container.name), \(container.isRunning ? "running" : container.state)")
    }
}
