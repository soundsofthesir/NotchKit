import Foundation
import Observation

@Observable
final class HabitManager {

    struct Habit: Identifiable, Codable {
        let id: UUID
        var name: String
        var completedDates: [String] = []  // ISO date strings

        var isCompletedToday: Bool { completedDates.contains(Self.todayKey) }
        var streak: Int {
            var count = 0
            var date = Date()
            let fmt = DateFormatter()
            fmt.dateFormat = "yyyy-MM-dd"
            while true {
                let key = fmt.string(from: date)
                if completedDates.contains(key) {
                    count += 1
                    date = Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date
                } else {
                    break
                }
            }
            return count
        }

        static var todayKey: String {
            let fmt = DateFormatter()
            fmt.dateFormat = "yyyy-MM-dd"
            return fmt.string(from: Date())
        }
    }

    var habits: [Habit] = []
    private static let storageKey = "habitTrackerData"

    func start() { load() }
    func stop() {}

    func toggle(_ id: UUID) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let today = Habit.todayKey
        if habits[idx].completedDates.contains(today) {
            habits[idx].completedDates.removeAll { $0 == today }
        } else {
            habits[idx].completedDates.append(today)
        }
        save()
    }

    func addHabit(_ name: String) {
        habits.append(Habit(id: UUID(), name: name))
        save()
    }

    func removeHabit(_ id: UUID) {
        habits.removeAll { $0.id == id }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(habits) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([Habit].self, from: data) else { return }
        habits = decoded
    }
}
