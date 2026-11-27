import Foundation

/// A plan with a start and end, e.g. "Gym 18:00–19:30".
public struct Event: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var start: Date
    public var end: Date
    public var note: String

    public init(id: UUID = UUID(), title: String, start: Date, end: Date, note: String = "") {
        self.id = id; self.title = title; self.start = start; self.end = end; self.note = note
    }
}

/// A single point in time with a notification, e.g. "Call Dad 17:00".
public struct Reminder: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var date: Date
    public var isDone: Bool
    public var note: String

    public init(id: UUID = UUID(), title: String, date: Date, isDone: Bool = false, note: String = "") {
        self.id = id; self.title = title; self.date = date; self.isDone = isDone; self.note = note
    }
}

/// A task for a day, without a set time.
public struct Todo: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    /// DayKey of the day it's planned for.
    public var day: String
    public var isDone: Bool

    public init(id: UUID = UUID(), title: String, day: String, isDone: Bool = false) {
        self.id = id; self.title = title; self.day = day; self.isDone = isDone
    }
}

/// One timed item on the day's timeline.
public enum AgendaEntry: Identifiable, Hashable, Sendable {
    case classSession(ClassSession)
    case event(Event)
    case reminder(Reminder)

    public var id: String {
        switch self {
        case .classSession(let s): "class-\(s.id)"
        case .event(let e): "event-\(e.id.uuidString)"
        case .reminder(let r): "reminder-\(r.id.uuidString)"
        }
    }

    func start(calendar: Calendar) -> TimeOfDay {
        switch self {
        case .classSession(let s): s.start
        case .event(let e): TimeOfDay(e.start, calendar: calendar)
        case .reminder(let r): TimeOfDay(r.date, calendar: calendar)
        }
    }
}

/// A local notification to schedule on the phone.
public struct PlannedNotification: Hashable, Sendable {
    public var id: String
    public var title: String
    public var body: String
    public var date: Date
}

extension Deadline.Kind {
    public var label: String {
        switch self {
        case .colloquium: "Colloquium"
        case .exam: "Exam"
        case .homework: "Homework"
        }
    }
}

extension AppData {
    /// Classes, plans and reminders on the given day, sorted by start time.
    public func agenda(on date: Date, calendar: Calendar = .current) -> [AgendaEntry] {
        var entries = classes(on: date, calendar: calendar).map(AgendaEntry.classSession)
        entries += events.filter { calendar.isDate($0.start, inSameDayAs: date) }.map(AgendaEntry.event)
        entries += reminders.filter { calendar.isDate($0.date, inSameDayAs: date) }.map(AgendaEntry.reminder)
        // Stable order for items at the same time: keep classes before plans before reminders.
        return entries.enumerated()
            .sorted { ($0.element.start(calendar: calendar), $0.offset) < ($1.element.start(calendar: calendar), $1.offset) }
            .map(\.element)
    }

    /// To-dos for the given day. On today, unfinished to-dos from earlier days are included too
    /// (oldest first), so nothing gets lost.
    public func todos(on date: Date, now: Date = Date(), calendar: Calendar = .current) -> [Todo] {
        let key = DayKey.make(date, calendar: calendar)
        let isToday = calendar.isDate(date, inSameDayAs: now)
        return todos
            .enumerated()
            .filter { $0.element.day == key || (isToday && !$0.element.isDone && $0.element.day < key) }
            .sorted { ($0.element.day, $0.offset) < ($1.element.day, $1.offset) }
            .map(\.element)
    }

    /// Notifications for open reminders (at their time) and due items — deadlines and dated,
    /// ungraded grade parts (1 week, 3 days and 1 day before
    /// at 18:00, and 08:00 on the day). Only future ones, soonest first, at most `limit`
    /// (iOS keeps at most 64 pending notifications per app).
    public func notificationPlan(now: Date = Date(), calendar: Calendar = .current, limit: Int = 60) -> [PlannedNotification] {
        var plan: [PlannedNotification] = []

        for reminder in reminders where !reminder.isDone && reminder.date > now {
            plan.append(PlannedNotification(id: "reminder-\(reminder.id.uuidString)",
                                            title: reminder.title,
                                            body: reminder.note.isEmpty ? "Reminder" : reminder.note,
                                            date: reminder.date))
        }

        let deadlineAlerts: [(daysBefore: Int, hour: Int, when: String)] = [
            (7, 18, "in 1 week"), (3, 18, "in 3 days"), (1, 18, "tomorrow"), (0, 8, "today"),
        ]
        for due in dueItems {
            let dueDay = calendar.startOfDay(for: due.date)
            let subject = due.subjectID.flatMap { id in subjects.first { $0.id == id }?.name }
            let what = [subject, due.label].compactMap { $0 }.joined(separator: " · ")
            for alert in deadlineAlerts {
                guard let day = calendar.date(byAdding: .day, value: -alert.daysBefore, to: dueDay),
                      let fire = calendar.date(bySettingHour: alert.hour, minute: 0, second: 0, of: day),
                      fire > now else { continue }
                let body = what.isEmpty ? "Due \(alert.when)" : "\(what) — \(alert.when)"
                plan.append(PlannedNotification(id: "deadline-\(due.id.uuidString)-\(alert.daysBefore)",
                                                title: due.title, body: body, date: fire))
            }
        }

        if let focus = activeFocus, focus.plannedEnd > now {
            let subject = focus.subjectID.flatMap { id in subjects.first { $0.id == id }?.name }
            plan.append(PlannedNotification(id: "focus-end", title: "Focus done",
                                            body: [subject, durationText(minutes: focus.plannedMinutes)]
                                                .compactMap { $0 }.joined(separator: " · ") + ". Time for a break.",
                                            date: focus.plannedEnd))
        }

        return Array(plan.sorted { $0.date < $1.date }.prefix(limit))
    }
}
