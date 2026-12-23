import SwiftUI

struct WorldClockSettings: View {

    let manager: WorldClockManager
    @AppStorage("worldClockZones") private var zones: String = "America/New_York,Europe/London,Asia/Tokyo"
    @State private var search: String = ""

    private var zoneList: [String] {
        zones.components(separatedBy: ",").filter { !$0.isEmpty }
    }

    private var filteredZones: [String] {
        let all = TimeZone.knownTimeZoneIdentifiers
        guard !search.isEmpty else { return [] }
        let query = search.lowercased()
        return all.filter { id in
            !zoneList.contains(id) && (
                id.lowercased().contains(query) ||
                displayLabel(id).lowercased().contains(query)
            )
        }
    }

    var body: some View {
        Form {
            Section("Active Time Zones") {
                if zoneList.isEmpty {
                    Text("No time zones added yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                ForEach(zoneList, id: \.self) { zone in
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(displayLabel(zone))
                                .font(.system(size: 12))
                            Text(zone)
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            removeZone(zone)
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.red.opacity(0.6))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section("Add Time Zone") {
                TextField("Search cities or zones...", text: $search)
                    .textFieldStyle(.roundedBorder)

                let results = Array(filteredZones.prefix(12))
                if !results.isEmpty {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(results, id: \.self) { zone in
                                Button {
                                    addZone(zone)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(displayLabel(zone))
                                                .font(.system(size: 12))
                                                .foregroundStyle(.primary)
                                            Text(zone)
                                                .font(.system(size: 9, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "plus.circle")
                                            .foregroundStyle(Color.accentColor)
                                    }
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 2)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                Divider()
                            }
                        }
                    }
                    .frame(maxHeight: 200)
                } else if !search.isEmpty {
                    Text("No matching time zones")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func displayLabel(_ identifier: String) -> String {
        let city = identifier.split(separator: "/").last.map(String.init) ?? identifier
        return city.replacingOccurrences(of: "_", with: " ")
    }

    private func addZone(_ zone: String) {
        var list = zoneList
        guard !list.contains(zone) else { return }
        list.append(zone)
        zones = list.joined(separator: ",")
        search = ""
        manager.loadClocks()
    }

    private func removeZone(_ zone: String) {
        var list = zoneList
        list.removeAll { $0 == zone }
        zones = list.joined(separator: ",")
        manager.loadClocks()
    }
}
