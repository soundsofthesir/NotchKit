import SwiftUI

struct KubernetesPodsWidget: NookWidget {

    let manager: K8sManager

    var identifier: WidgetIdentifier { .kubernetesPods }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        K8sView().environment(manager)
    }

    func settingsView() -> some View {
        K8sSettings()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let errors = manager.pods.filter(\.isError).count
        if errors > 0 {
            HStack(spacing: 3) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 7))
                    .foregroundStyle(.red.opacity(0.6))
                Text("\(errors)")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.red.opacity(0.7))
            }
        } else if !manager.pods.isEmpty {
            HStack(spacing: 3) {
                Image(systemName: "helm")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.4))
                Text("\(manager.pods.count)")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.green.opacity(0.7))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
