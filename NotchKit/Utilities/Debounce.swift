import Foundation

extension Double {
    /// Returns self if non-zero, otherwise nil.
    var nonZero: Double? { self != 0 ? self : nil }
}

/// Debounces a closure, only executing after the specified interval
/// has passed without another call.
final class Debouncer {
    private let interval: TimeInterval
    private var workItem: DispatchWorkItem?
    private let queue: DispatchQueue

    init(interval: TimeInterval, queue: DispatchQueue = .main) {
        self.interval = interval
        self.queue = queue
    }

    func call(_ action: @escaping () -> Void) {
        workItem?.cancel()
        let item = DispatchWorkItem(block: action)
        workItem = item
        queue.asyncAfter(deadline: .now() + interval, execute: item)
    }

    func cancel() {
        workItem?.cancel()
        workItem = nil
    }
}

/// Throttles a closure, ensuring it executes at most once per interval.
final class Throttler {
    private let interval: TimeInterval
    private var lastExecution: Date = .distantPast
    private let queue: DispatchQueue

    init(interval: TimeInterval, queue: DispatchQueue = .main) {
        self.interval = interval
        self.queue = queue
    }

    func call(_ action: @escaping () -> Void) {
        let now = Date()
        guard now.timeIntervalSince(lastExecution) >= interval else { return }
        lastExecution = now
        queue.async(execute: action)
    }
}
