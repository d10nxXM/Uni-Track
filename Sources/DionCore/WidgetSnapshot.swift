import Foundation

/// A class, plan or reminder coming up, with real dates.
public struct UpcomingItem: Identifiable, Hashable, Sendable {
    public var entry: AgendaEntry
    public var start: Date
    /// Nil for reminders.
    public var end: Date?

    public var id: String { "\(entry.id)-\(start.timeIntervalSince1970)" }

    public func isNow(_ now: Date) -> Bool {
        guard let end else { return false }
        return start <= now && now < end
    }

    public var title: String {
        switch entry {
        case .classSession(let s): s.subjectName
        case .event(let e): e.title
        case .reminder(let r): r.title
        }
    }

    /// "Lecture · 101", the plan's note, or "Reminder".
    public var subtitle: String {
        switch entry {
        case .classSession(let s):
            var parts = [s.slot.kind.label, s.room]
            if s.status == .changed { parts.insert("Changed", at: 0) }
            return parts.filter { !$0.isEmpty }.joined(separator: " · ")
        case .event(let e): return e.note.isEmpty ? "Plan" : e.note
        case .reminder: return "Reminder"
        }
    }
}

/// What the home-screen widget shows at one moment.
public struct WidgetSnapshot: Hashable, Sendable {
    /// Ongoing first, then the next ones (up to 3).
    public var upcoming: [UpcomingItem]
    /// Deadlines and dated grade parts in the next two weeks (up to 3).
    public var due: [DueItem]
    public var openTodos: Int

    public init(upcoming: [UpcomingItem], due: [DueItem], openTodos: Int) {
        self.upcoming = upcoming; self.due = due; self.openTodos = openTodos
    }
}

extension AppData {
    /// Everything still ahead (or ongoing) in the next `days` days, soonest first.
    /// Cancelled classes and done reminders are left out.
    public func upcomingItems(now: Date = Date(), days: Int = 7, calendar: Calendar = .current) -> [UpcomingItem] {
        let today = calendar.startOfDay(for: now)
        var items: [UpcomingItem] = []
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            for entry in agenda(on: day, calendar: calendar) {
                switch entry {
                case .classSession(let s):
                    guard s.status != .cancelled else { continue }
                    items.append(UpcomingItem(entry: entry, start: s.start.date(on: day, calendar: calendar),
                                              end: s.end.date(on: day, calendar: calendar)))
                case .event(let e):
                    items.append(UpcomingItem(entry: entry, start: e.start, end: e.end))
                case .reminder(let r):
                    guard !r.isDone else { continue }
                    items.append(UpcomingItem(entry: entry, start: r.date, end: nil))
                }
            }
        }
        return items
            .filter { ($0.end ?? $0.start) > now || $0.start >= now }
            .sorted { $0.start < $1.start }
    }

    public func widgetSnapshot(now: Date = Date(), calendar: Calendar = .current) -> WidgetSnapshot {
        let upcoming = upcomingItems(now: now, calendar: calendar)
        let ongoing = upcoming.filter { $0.isNow(now) }
        let next = upcoming.filter { !$0.isNow(now) }
        return WidgetSnapshot(
            upcoming: Array((ongoing + next).prefix(3)),
            due: Array(dueItems.filter { (0...14).contains($0.daysLeft(from: now, calendar: calendar)) }.prefix(3)),
            openTodos: todos(on: now, now: now, calendar: calendar).filter { !$0.isDone }.count)
    }

    /// Moments in the next 24 hours when the widget's content changes (a class starts or ends,
    /// a reminder passes, a new day begins), soonest first.
    public func widgetRefreshDates(now: Date = Date(), calendar: Calendar = .current) -> [Date] {
        let limit = now.addingTimeInterval(24 * 3600)
        var dates = upcomingItems(now: now, days: 2, calendar: calendar).flatMap { [$0.start, $0.end].compactMap { $0 } }
        if let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
            dates.append(midnight)
        }
        return Array(Set(dates.filter { $0 > now && $0 <= limit })).sorted()
    }
}
