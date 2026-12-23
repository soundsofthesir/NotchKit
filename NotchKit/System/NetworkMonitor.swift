import Foundation
import Network
import Observation
import os

/// Monitors network connectivity using NWPathMonitor.
/// Fires instantly on changes — no polling required.
@Observable
final class NetworkMonitor {

    var isConnected: Bool = true

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.notchkit.network", qos: .utility)

    // MARK: - Lifecycle

    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            DispatchQueue.main.async {
                guard let self, self.isConnected != connected else { return }
                self.isConnected = connected
                Logger.network.info("Network \(connected ? "connected" : "disconnected")")
            }
        }
        monitor.start(queue: queue)
        Logger.network.info("NetworkMonitor started")
    }

    func stop() {
        monitor.cancel()
    }
}
