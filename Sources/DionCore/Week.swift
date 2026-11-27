import Foundation

/// Everything on one day, for the week overview.
public struct DayOverview: Identifiable, Hashable, Sendable {
    public var day: Date
    public var agenda: [AgendaEntry]
    public var due: [DueItem]
    public var openTodos: Int

    public var id: Date { day }
    public var isEmpty: Bool { agenda.isEmpty && due.isEmpty && openTodos == 0 }

    /// Classes that take place (not cancelled).
    public var classes: [ClassSession] {
        agenda.compactMap { entry in
            if case .classSession(let s) = entry, s.status != .cancelled { return s }
            return nil
        }
    }
}

public enum Week {
    /// The seven days (Monday first, at midnight) of the week containing `date`.
    public static func days(containing date: Date, calendar: Calendar = .current) -> [Date] {
        let day = calendar.startOfDay(for: date)
        let daysSinceMonday = (calendar.component(.weekday, from: day) + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: day) else { return [day] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }
    }
}

extension AppData {
    public func weekOverview(containing date: Date, now: Date = Date(),
                             calendar: Calendar = .current) -> [DayOverview] {
        Week.days(containing: date, calendar: calendar).map { day in
            DayOverview(day: day,
                        agenda: agenda(on: day, calendar: calendar),
                        due: dueItems(on: day, calendar: calendar),
                        openTodos: todos(on: day, now: now, calendar: calendar).filter { !$0.isDone }.count)
        }
    }
}

extension [DayOverview] {
    /// Classes that take place this week.
    public var classCount: Int { reduce(0) { $0 + $1.classes.count } }

    /// Total time in class this week, in minutes.
    public var classMinutes: Int {
        reduce(0) { total, day in
            total + day.classes.reduce(0) { $0 + Swift.max(0, $1.end.minutes - $1.start.minutes) }
        }
    }

    public var dueCount: Int { reduce(0) { $0 + $1.due.count } }
}
