import Foundation
import Observation
import os

/// Reads CPU, memory, and disk usage via Mach host statistics.
@Observable
final class SystemStatsManager {

    var cpuUsage: Double = 0        // 0.0 to 1.0
    var memoryUsed: Double = 0      // 0.0 to 1.0
    var memoryUsedGB: Double = 0
    var memoryTotalGB: Double = 0
    var diskUsed: Double = 0        // 0.0 to 1.0
    var diskUsedGB: Double = 0
    var diskTotalGB: Double = 0

    /// Rolling history for sparklines (last 60 samples = 60 seconds at 1s interval).
    var cpuHistory: [Double] = []
    var memHistory: [Double] = []

    private var timer: Timer?
    private var prevCPUInfo: host_cpu_load_info?
    private let historyLength = 60

    // MARK: - Consumers

    /// An independent owner of the sampling loop.
    ///
    /// This manager has two unrelated callers: the System Stats widget, started
    /// and stopped by the registry's activate/deactivate lifecycle, and the notch
    /// label, which needs CPU/memory sampling whenever its source asks for it --
    /// including while the widget is disabled. Plain start/stop cannot serve both:
    /// a second `start()` used to assign over a live timer and leak the old one
    /// (the hazard documented in `AppState.suspend()`), and a single `stop()` from
    /// either caller would silently freeze the other.
    ///
    /// So the loop is reference-counted: it runs while at least one consumer wants
    /// it, and only the last one to leave stops it.
    enum Consumer: String, CaseIterable {
        case widget
        case notchLabel
    }

    private var consumers: Set<Consumer> = []

    /// Whether the sampling loop is currently running. Exposed for diagnostics.
    var isSampling: Bool { timer != nil }

    // MARK: - Lifecycle

    func start(consumer: Consumer = .widget) {
        consumers.insert(consumer)
        guard timer == nil else { return }

        readAll()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.readAll()
        }
        Logger.widget.info("SystemStatsManager started for \(consumer.rawValue, privacy: .public)")
    }

    func stop(consumer: Consumer = .widget) {
        consumers.remove(consumer)
        guard consumers.isEmpty else {
            Logger.widget.debug("SystemStatsManager still sampling for \(self.consumers.count) consumer(s)")
            return
        }

        timer?.invalidate()
        timer = nil
        // Drop the CPU baseline. It is one half of a delta, so keeping it across
        // a pause would make the first sample after restart an average over the
        // entire gap -- across a sleep, a meaningless spike.
        prevCPUInfo = nil
    }

    // MARK: - Reads

    private func readAll() {
        readCPU()
        readMemory()
        readDisk()
    }

    private func readCPU() {
        var cpuInfo = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)

        let result = withUnsafeMutablePointer(to: &cpuInfo) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }

        guard result == KERN_SUCCESS else { return }

        if let prev = prevCPUInfo {
            let userDiff = Double(cpuInfo.cpu_ticks.0 - prev.cpu_ticks.0)
            let sysDiff = Double(cpuInfo.cpu_ticks.1 - prev.cpu_ticks.1)
            let idleDiff = Double(cpuInfo.cpu_ticks.2 - prev.cpu_ticks.2)
            let niceDiff = Double(cpuInfo.cpu_ticks.3 - prev.cpu_ticks.3)
            let total = userDiff + sysDiff + idleDiff + niceDiff
            if total > 0 {
                cpuUsage = (userDiff + sysDiff + niceDiff) / total
            }
        }
        prevCPUInfo = cpuInfo
        appendHistory(&cpuHistory, value: cpuUsage)
    }

    private func readMemory() {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)

        let result = withUnsafeMutablePointer(to: &stats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }

        guard result == KERN_SUCCESS else { return }

        let pageSize = Double(vm_kernel_page_size)
        let active = Double(stats.active_count) * pageSize
        let wired = Double(stats.wire_count) * pageSize
        let compressed = Double(stats.compressor_page_count) * pageSize
        let used = active + wired + compressed

        let total = Double(ProcessInfo.processInfo.physicalMemory)
        memoryUsed = total > 0 ? used / total : 0
        memoryUsedGB = used / 1_073_741_824
        memoryTotalGB = total / 1_073_741_824
        appendHistory(&memHistory, value: memoryUsed)
    }

    private func readDisk() {
        guard let attrs = try? FileManager.default.attributesOfFileSystem(forPath: "/") else { return }
        let total = (attrs[.systemSize] as? Int64) ?? 0
        let free = (attrs[.systemFreeSize] as? Int64) ?? 0
        let used = total - free
        diskTotalGB = Double(total) / 1_073_741_824
        diskUsedGB = Double(used) / 1_073_741_824
        diskUsed = total > 0 ? Double(used) / Double(total) : 0
    }

    private func appendHistory(_ array: inout [Double], value: Double) {
        array.append(value)
        if array.count > historyLength { array.removeFirst() }
    }
}
