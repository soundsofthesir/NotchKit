import Foundation
import Observation

/// Monitors Kubernetes pod status via kubectl.
@Observable
final class K8sManager {

    struct Pod: Identifiable {
        let id: String
        let name: String
        let status: String
        let ready: String
        let restarts: Int
        let age: String

        var isRunning: Bool { status == "Running" }
        var isError: Bool { status.contains("Error") || status.contains("CrashLoop") || status.contains("ImagePull") }
    }

    var pods: [Pod] = []
    var isAvailable = false
    private var refreshTimer: Timer?

    var namespace: String {
        get { UserDefaults.standard.string(forKey: "k8sNamespace") ?? "default" }
        set { UserDefaults.standard.set(newValue, forKey: "k8sNamespace") }
    }

    var context: String {
        get { UserDefaults.standard.string(forKey: "k8sContext") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "k8sContext") }
    }

    func start() {
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            var cmd = "kubectl get pods -n \(shellEscape(self.namespace)) --no-headers"
            if !self.context.isEmpty { cmd += " --context \(shellEscape(self.context))" }
            cmd += " 2>/dev/null"
            let result = runShell(cmd, timeout: 10)
            let available = result.exit == 0
            let parsed = Self.parse(result.output)
            DispatchQueue.main.async {
                self.isAvailable = available
                self.pods = parsed
            }
        }
    }

    func restartPod(_ name: String) {
        let ns = namespace
        let ctx = context
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var cmd = "kubectl delete pod \(shellEscape(name)) -n \(shellEscape(ns))"
            if !ctx.isEmpty { cmd += " --context \(shellEscape(ctx))" }
            _ = runShell(cmd, timeout: 15)
            self?.refresh()
        }
    }

    private static func parse(_ output: String) -> [Pod] {
        output.split(separator: "\n", omittingEmptySubsequences: true).compactMap { line in
            let parts = line.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            guard parts.count >= 5 else { return nil }
            return Pod(
                id: parts[0],
                name: parts[0],
                status: parts[2],
                ready: parts[1],
                restarts: Int(parts[3]) ?? 0,
                age: parts[4]
            )
        }
    }
}
