import EventKit
import Observation
import os

/// Manages EventKit access and provides upcoming calendar events.
@Observable
final class CalendarManager {

    let eventStore = EKEventStore()

    var events: [EKEvent] = []
    var authorizationStatus: EKAuthorizationStatus = .notDetermined
    var availableCalendars: [EKCalendar] = []
    var selectedCalendarIDs: Set<String> = []

    private var isStarted = false

    // MARK: - Lifecycle

    func start() {
        guard !isStarted else { return }
        isStarted = true

        updateAuthorizationStatus()

        if authorizationStatus == .fullAccess || authorizationStatus == .authorized {
            loadCalendars()
            fetchEvents()
            registerNotifications()
        } else {
            requestAccess()
        }
    }

    func stop() {
        NotificationCenter.default.removeObserver(self)
        isStarted = false
    }

    // MARK: - Access

    private func updateAuthorizationStatus() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
    }

    private func requestAccess() {
        eventStore.requestFullAccessToEvents { [weak self] granted, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.updateAuthorizationStatus()
                if granted {
                    Logger.calendar.info("Calendar access granted")
                    self.loadCalendars()
                    self.fetchEvents()
                    self.registerNotifications()
                } else {
                    Logger.calendar.warning("Calendar access denied: \(error?.localizedDescription ?? "unknown")")
                }
            }
        }
    }

    // MARK: - Fetch Events

    func fetchEvents() {
        let calendars = selectedCalendars()
        guard !calendars.isEmpty else {
            events = []
            return
        }

        let now = Date()
        let startOfDay = Calendar.current.startOfDay(for: now)
        let endDate = Calendar.current.date(byAdding: .day, value: 3, to: startOfDay)!

        let predicate = eventStore.predicateForEvents(
            withStart: startOfDay,
            end: endDate,
            calendars: calendars
        )

        let fetched = eventStore.events(matching: predicate)
            .filter { !$0.isAllDay } // Filter all-day events by default
            .sorted { $0.startDate < $1.startDate }

        events = fetched
        Logger.calendar.info("Fetched \(fetched.count) events")
    }

    // MARK: - Calendars

    private func loadCalendars() {
        availableCalendars = eventStore.calendars(for: .event)
            .sorted { $0.title < $1.title }

        // Default: select all calendars
        if selectedCalendarIDs.isEmpty {
            selectedCalendarIDs = Set(availableCalendars.map(\.calendarIdentifier))
        }
    }

    private func selectedCalendars() -> [EKCalendar] {
        if selectedCalendarIDs.isEmpty {
            return availableCalendars
        }
        return availableCalendars.filter { selectedCalendarIDs.contains($0.calendarIdentifier) }
    }

    // MARK: - Notifications

    private func registerNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(storeChanged),
            name: .EKEventStoreChanged,
            object: eventStore
        )
    }

    @objc private func storeChanged(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            self?.fetchEvents()
        }
    }
}
