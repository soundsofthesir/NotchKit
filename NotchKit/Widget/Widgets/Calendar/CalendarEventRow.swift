import SwiftUI
import EventKit

/// A single calendar event row showing time, color dot, and title.
struct CalendarEventRow: View {

    let event: EKEvent

    var body: some View {
        HStack(spacing: 6) {
            // Calendar color dot
            Circle()
                .fill(Color(cgColor: event.calendar.cgColor))
                .frame(width: 5, height: 5)

            // Time
            Text(timeString)
                .font(.system(size: 9, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.5))
                .frame(width: 34, alignment: .leading)

            // Title -- takes all remaining space
            Text(event.title ?? "Untitled")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            // NOW badge or relative time
            if isOngoing {
                Text("NOW")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(.green.opacity(0.2)))
                    .fixedSize()
            } else if isUpcoming {
                Text(relativeTimeString)
                    .font(.system(size: 8).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.35))
                    .fixedSize()
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(isOngoing ? .white.opacity(0.06) : .clear)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(event.title ?? "Event") at \(timeString)\(isOngoing ? ", happening now" : "")")
    }

    // MARK: - Computed

    /// Shared: building a DateFormatter per row per render is expensive, and
    /// every row renders together as the nook opens.
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private var timeString: String {
        Self.timeFormatter.string(from: event.startDate)
    }

    private var isOngoing: Bool {
        let now = Date()
        return event.startDate <= now && event.endDate > now
    }

    private var isUpcoming: Bool {
        event.startDate > Date()
    }

    private var relativeTimeString: String {
        let interval = event.startDate.timeIntervalSinceNow
        guard interval > 0 else { return "" }
        let minutes = Int(interval / 60)
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        return "\(hours)h"
    }
}
