import SwiftUI
import EventKit
import AppKit

/// Calendar widget view: scrollable list of upcoming events.
struct CalendarView: View {

    @Environment(CalendarManager.self) private var manager

    var body: some View {
        Group {
            switch manager.authorizationStatus {
            case .fullAccess, .authorized:
                if manager.events.isEmpty {
                    emptyState
                } else {
                    eventsList
                }
            case .notDetermined:
                requestAccessView
            default:
                deniedView
            }
        }
        .padding(4)
    }

    // MARK: - Events List

    @ViewBuilder
    private var eventsList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 2) {
                ForEach(groupedByDay, id: \.key) { day, events in
                    // Day header
                    if !Calendar.current.isDateInToday(day) {
                        Text(dayHeaderString(day))
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.5))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.top, 6)
                    }

                    ForEach(events, id: \.eventIdentifier) { event in
                        CalendarEventRow(event: event)
                    }
                }
            }
        }
    }

    // MARK: - Grouped Data

    private var groupedByDay: [(key: Date, value: [EKEvent])] {
        let grouped = Dictionary(grouping: manager.events) { event in
            Calendar.current.startOfDay(for: event.startDate)
        }
        return grouped.sorted { $0.key < $1.key }
    }

    private func dayHeaderString(_ date: Date) -> String {
        if Calendar.current.isDateInTomorrow(date) {
            return "Tomorrow"
        }
        return Self.dayHeaderFormatter.string(from: date)
    }

    private static let dayHeaderFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter
    }()

    // MARK: - Empty / Access States

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "calendar")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text("Nothing upcoming")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var requestAccessView: some View {
        VStack(spacing: 6) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 20))
                .foregroundStyle(.yellow.opacity(0.6))
            Text("Calendar access needed")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var deniedView: some View {
        VStack(spacing: 6) {
            Image(systemName: "lock.shield")
                .font(.system(size: 20))
                .foregroundStyle(.red.opacity(0.5))
            Text("Calendar access denied")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
            Text("Grant access in System Settings > Privacy")
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.4))
            Button("Open Settings") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                    NSWorkspace.shared.open(url)
                }
            }
            .font(.system(size: 9))
            .foregroundStyle(.blue)
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
