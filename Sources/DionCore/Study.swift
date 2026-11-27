import Foundation

/// Time spent studying, from the focus timer or added by hand.
public struct StudySession: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    /// Nil for general study not tied to a subject.
    public var subjectID: UUID?
    public var start: Date
    public var minutes: Int

    public init(id: UUID = UUID(), subjectID: UUID?, start: Date, minutes: Int) {
        self.id = id; self.subjectID = subjectID; self.start = start; self.minutes = minutes
    }

    public var end: Date { start.addingTimeInterval(TimeInterval(minutes * 60)) }
}

/// A running focus timer. Saved with the data, so it keeps running when the app is closed.
public struct FocusTimer: Codable, Hashable, Sendable {
    public var subjectID: UUID?
    public var start: Date
    public var plannedMinutes: Int

    public init(subjectID: UUID?, start: Date, plannedMinutes: Int) {
        self.subjectID = subjectID; self.start = start; self.plannedMinutes = plannedMinutes
    }

    public var plannedEnd: Date { start.addingTimeInterval(TimeInterval(plannedMinutes * 60)) }

    public func elapsedSeconds(at now: Date) -> TimeInterval { Swift.max(0, now.timeIntervalSince(start)) }

    /// 0–1 of the planned time; stays at 1 in overtime.
    public func progress(at now: Date) -> Double {
        plannedMinutes <= 0 ? 1 : Swift.min(1, elapsedSeconds(at: now) / Double(plannedMinutes * 60))
    }

    public func isOver(at now: Date) -> Bool { now >= plannedEnd }

    /// Seconds left of the planned time (0 in overtime).
    public func remainingSeconds(at now: Date) -> TimeInterval { Swift.max(0, plannedEnd.timeIntervalSince(now)) }
}

/// An upcoming exam, midterm or deadline with what's been done for it.
public struct ExamCard: Identifiable, Hashable, Sendable {
    public var due: DueItem
    public var topicsLearned: Int
    public var topicsTotal: Int
    /// Minutes studied for the subject in the last 30 days.
    public var minutesStudied: Int
    public var id: UUID { due.id }
}

/// Study time of one subject in a week.
public struct SubjectStudyTime: Identifiable, Hashable, Sendable {
    /// Nil for general study.
    public var subjectID: UUID?
    public var minutes: Int
    public var id: String { subjectID?.uuidString ?? "general" }
}

extension AppData {
    // MARK: Timer

    /// Stops the timer and records the time actually spent (at least 1 minute). Returns the saved session.
    @discardableResult
    public mutating func finishFocus(at now: Date = Date()) -> StudySession? {
        guard let focus = activeFocus else { return nil }
        activeFocus = nil
        let minutes = Int((focus.elapsedSeconds(at: now) / 60).rounded())
        guard minutes >= 1 else { return nil }
        let session = StudySession(subjectID: focus.subjectID, start: focus.start, minutes: minutes)
        studySessions.append(session)
        return session
    }

    // MARK: Stats

    /// Minutes per subject in the week (Monday–Sunday) containing `date`, most studied first.
    public func studyTime(inWeekOf date: Date, calendar: Calendar = .current) -> [SubjectStudyTime] {
        let days = Week.days(containing: date, calendar: calendar)
        guard let first = days.first, let last = days.last,
              let end = calendar.date(byAdding: .day, value: 1, to: last) else { return [] }
        var minutes: [UUID?: Int] = [:]
        for s in studySessions where s.start >= first && s.start < end {
            minutes[s.subjectID, default: 0] += s.minutes
        }
        return minutes.map { SubjectStudyTime(subjectID: $0.key, minutes: $0.value) }
            .sorted { ($0.minutes, $0.id) > ($1.minutes, $1.id) }
    }

    /// Days in a row with some study, ending today (or yesterday, if nothing yet today).
    public func studyStreak(now: Date = Date(), calendar: Calendar = .current) -> Int {
        let days = Set(studySessions.map { DayKey.make($0.start, calendar: calendar) })
        var day = calendar.startOfDay(for: now)
        if !days.contains(DayKey.make(day, calendar: calendar)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var count = 0
        while days.contains(DayKey.make(day, calendar: calendar)) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    /// Minutes studied for a subject since `since`.
    public func minutesStudied(for subjectID: UUID, since: Date) -> Int {
        studySessions.filter { $0.subjectID == subjectID && $0.start >= since }.reduce(0) { $0 + $1.minutes }
    }

    /// The next exams, midterms and deadlines (today included) within `days`, soonest first.
    /// Topics come from the grade part when the item is one, otherwise from the subject.
    public func upcomingExams(now: Date = Date(), days: Int = 45, limit: Int = 5,
                              calendar: Calendar = .current) -> [ExamCard] {
        let monthAgo = calendar.date(byAdding: .day, value: -30, to: now) ?? now
        return dueItems
            .filter { (0...days).contains($0.daysLeft(from: now, calendar: calendar)) }
            .prefix(limit)
            .map { due in
                let subject = due.subjectID.flatMap { id in subjects.first { $0.id == id } }
                let part = subject?.parts.first { $0.id == due.id }
                let topics = part.map(\.notes.topics).flatMap { $0.isEmpty ? nil : $0 } ?? subject?.notes.topics ?? []
                return ExamCard(due: due,
                                topicsLearned: topics.filter(\.isDone).count,
                                topicsTotal: topics.count,
                                minutesStudied: subject.map { minutesStudied(for: $0.id, since: monthAgo) } ?? 0)
            }
    }
}

/// "1 h 25 min", "45 min", "2 h".
public func durationText(minutes: Int) -> String {
    let h = minutes / 60, m = minutes % 60
    if h == 0 { return "\(m) min" }
    return m == 0 ? "\(h) h" : "\(h) h \(m) min"
}
