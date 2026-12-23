import SwiftUI

/// Calendar widget -- shows upcoming events from EventKit.
struct CalendarWidget: NookWidget {

    let manager: CalendarManager

    var identifier: WidgetIdentifier { .calendar }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        CalendarView()
            .environment(manager)
    }

    func settingsView() -> some View {
        CalendarSettings()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        // Compact: show next event title and time
        CalendarLiveActivityView(manager: manager)
    }

    func onActivate() {
        manager.start()
    }

    func onDeactivate() {
        manager.stop()
    }
}

/// Compact calendar indicator for the closed notch.
struct CalendarLiveActivityView: View {

    let manager: CalendarManager

    var body: some View {
        if let next = nextEvent {
            HStack(spacing: 4) {
                Circle()
                    .fill(Color(cgColor: next.calendar.cgColor))
                    .frame(width: 4, height: 4)
                Text(next.title ?? "Event")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
                Text(timeUntil(next))
                    .font(.system(size: 8).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
    }

    private var nextEvent: EKEvent? {
        manager.events.first { $0.startDate > Date() }
    }

    private func timeUntil(_ event: EKEvent) -> String {
        let minutes = Int(event.startDate.timeIntervalSinceNow / 60)
        if minutes < 1 { return "now" }
        if minutes < 60 { return "\(minutes)m" }
        return "\(minutes / 60)h"
    }
}

import EventKit
