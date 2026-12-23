import SwiftUI

struct K8sView: View {

    @Environment(K8sManager.self) private var manager

    var body: some View {
        if !manager.isAvailable {
            VStack(spacing: 6) {
                Image(systemName: "helm")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.3))
                Text("kubectl not available")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
                Text("Install kubectl and configure a context")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.25))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if manager.pods.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.3))
                Text("No pods in \(manager.namespace)")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(manager.pods) { pod in
                        K8sPodCard(pod: pod, manager: manager)
                    }
                }
                .padding(6)
            }
        }
    }
}

struct K8sPodCard: View {

    let pod: K8sManager.Pod
    let manager: K8sManager

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(statusColor)
                .frame(width: 6, height: 6)

            VStack(alignment: .leading, spacing: 1) {
                Text(pod.name)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(pod.status)
                        .font(.system(size: 8))
                        .foregroundStyle(statusColor.opacity(0.8))
                    Text(pod.ready)
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.3))
                    if pod.restarts > 0 {
                        Text("\(pod.restarts)x")
                            .font(.system(size: 8))
                            .foregroundStyle(.orange.opacity(0.6))
                    }
                    Text(pod.age)
                        .font(.system(size: 8))
                        .foregroundStyle(.white.opacity(0.25))
                }
            }

            Spacer()

            Button { manager.restartPod(pod.name) } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.3))
            }
            .buttonStyle(.plain)
        }
        .widgetCard(isActive: pod.isRunning)
    }

    private var statusColor: Color {
        if pod.isError { return .red }
        if pod.isRunning { return .green }
        return .yellow
    }
}
