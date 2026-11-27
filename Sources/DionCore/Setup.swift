import Foundation

/// What the semester prompt on Today and Uni should say, if anything.
public enum SetupPrompt: Hashable, Sendable {
    /// Nothing set up yet.
    case start
    /// The current semester's subjects have no classes yet.
    case resume
    /// The current semester's end date has passed: finish it.
    case finish
    /// Every semester is finished: start the next one.
    case next
}

extension Semester {
    /// Likely dates for the semester running at (or starting after) `today`:
    /// winter 1 Oct – 31 Jan (from August on), summer 15 Feb – 15 Jun (from February on).
    public static func suggested(for today: Date = Date(), calendar: Calendar = .current) -> Semester {
        let year = calendar.component(.year, from: today)
        let month = calendar.component(.month, from: today)
        func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12)) ?? today
        }
        switch month {
        case 8...12: return Semester(start: date(year, 10, 1), end: date(year + 1, 1, 31))
        case 1: return Semester(start: date(year - 1, 10, 1), end: date(year, 1, 31))
        default: return Semester(start: date(year, 2, 15), end: date(year, 6, 15))
        }
    }
}

/// The weekly timetable at a glance, for the end of setup.
public struct WeekTemplateSummary: Sendable {
    public var subjects: Int
    public var classes: Int
    public var minutes: Int
    /// Calendar weekday (1 = Sunday) → that day's slots with their subject, sorted by time.
    public var byWeekday: [Int: [(subjectID: UUID, slot: ClassSlot)]]
}

extension AppData {
    public func setupPrompt(today: Date = Date(), calendar: Calendar = .current) -> SetupPrompt? {
        guard let current = currentSemester else {
            return semesters.isEmpty && subjects.isEmpty ? .start : (semesters.isEmpty ? nil : .next)
        }
        if let dates = current.dates, calendar.startOfDay(for: dates.end) < calendar.startOfDay(for: today) {
            return .finish
        }
        let active = activeSubjects
        if active.isEmpty { return .start }
        if active.allSatisfy({ $0.slots.isEmpty }) { return .resume }
        return nil
    }

    /// The regular weekly timetable (ignores one-off changes).
    public var weekTemplate: WeekTemplateSummary {
        var byWeekday: [Int: [(subjectID: UUID, slot: ClassSlot)]] = [:]
        let subjects = activeSubjects
        for subject in subjects {
            for slot in subject.slots { byWeekday[slot.weekday, default: []].append((subject.id, slot)) }
        }
        let slots = subjects.flatMap(\.slots)
        return WeekTemplateSummary(
            subjects: subjects.count,
            classes: slots.count,
            minutes: slots.reduce(0) { $0 + Swift.max(0, $1.end.minutes - $1.start.minutes) },
            byWeekday: byWeekday.mapValues { $0.sorted { $0.slot.start < $1.slot.start } })
    }
}
