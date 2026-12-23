import Foundation
import Observation

@Observable
final class WorldClockManager {

    struct ClockEntry: Identifiable {
        let id: String
        let label: String
        let timeZone: TimeZone
        var time: String = ""
        var date: String = ""
        var offset: String = ""
    }

    var clocks: [ClockEntry] = []
    private var refreshTimer: Timer?

    func start() {
        loadClocks()
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func loadClocks() {
        let raw = UserDefaults.standard.string(forKey: "worldClockZones") ?? "America/New_York,Europe/London,Asia/Tokyo"
        let zones = raw.components(separatedBy: ",").filter { !$0.isEmpty }
        clocks = zones.compactMap { id in
            guard let tz = TimeZone(identifier: id.trimmingCharacters(in: .whitespaces)) else { return nil }
            let label = tz.identifier.split(separator: "/").last.map(String.init) ?? tz.abbreviation() ?? id
            return ClockEntry(id: id, label: label.replacingOccurrences(of: "_", with: " "), timeZone: tz)
        }
    }

    func refresh() {
        let now = Date()
        let timeFmt = DateFormatter()
        timeFmt.dateFormat = "HH:mm"
        let dateFmt = DateFormatter()
        dateFmt.dateFormat = "EEE"
        let local = TimeZone.current

        for i in clocks.indices {
            timeFmt.timeZone = clocks[i].timeZone
            dateFmt.timeZone = clocks[i].timeZone
            clocks[i].time = timeFmt.string(from: now)
            clocks[i].date = dateFmt.string(from: now)
            let totalMinutes = (clocks[i].timeZone.secondsFromGMT() - local.secondsFromGMT()) / 60
            let hours = totalMinutes / 60
            let mins = abs(totalMinutes % 60)
            if mins == 0 {
                clocks[i].offset = hours >= 0 ? "+\(hours)h" : "\(hours)h"
            } else {
                let sign = totalMinutes >= 0 ? "+" : "-"
                clocks[i].offset = "\(sign)\(abs(hours)):\(String(format: "%02d", mins))"
            }
        }
    }
}
