import Foundation
import Observation

@Observable
final class CountdownManager {

    struct CountdownEvent: Identifiable, Codable {
        let id: UUID
        var name: String
        var targetDate: Date

        var remaining: String {
            let diff = targetDate.timeIntervalSinceNow
            guard diff > 0 else { return "Now!" }
            let days = Int(diff) / 86400
            let hours = (Int(diff) % 86400) / 3600
            let minutes = (Int(diff) % 3600) / 60
            if days > 0 { return "\(days)d \(hours)h" }
            if hours > 0 { return "\(hours)h \(minutes)m" }
            return "\(minutes)m"
        }

        var isPast: Bool { targetDate < Date() }
    }

    var events: [CountdownEvent] = []
    private var refreshTimer: Timer?
    private static let storageKey = "countdownEvents"

    func start() {
        load()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            DispatchQueue.main.async { self?.objectWillChange() }
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    private func objectWillChange() {
        // Force SwiftUI re-render by touching the array
        let current = events
        events = current
    }

    func addEvent(name: String, date: Date) {
        events.append(CountdownEvent(id: UUID(), name: name, targetDate: date))
        save()
    }

    func removeEvent(_ id: UUID) {
        events.removeAll { $0.id == id }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(events) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([CountdownEvent].self, from: data) else { return }
        events = decoded
    }
}
