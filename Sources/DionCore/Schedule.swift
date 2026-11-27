import Foundation

/// A calendar day as "yyyy-MM-dd", independent of time zone shifts.
public enum DayKey {
    public static func make(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    public static func date(_ key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

/// A time of day, stored in JSON as "HH:mm".
public struct TimeOfDay: Hashable, Comparable, Sendable, Codable {
    /// Minutes since midnight, 0..<1440.
    public var minutes: Int

    public init(minutes: Int) {
        self.minutes = Swift.min(Swift.max(minutes, 0), 24 * 60 - 1)
    }

    public init(hour: Int, minute: Int = 0) {
        self.init(minutes: hour * 60 + minute)
    }

    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        self.init(hour: c.hour ?? 0, minute: c.minute ?? 0)
    }

    public var hour: Int { minutes / 60 }
    public var minute: Int { minutes % 60 }
    public var text: String { String(format: "%02d:%02d", hour, minute) }

    /// This time on the given day.
    public func date(on day: Date, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    public static func < (lhs: TimeOfDay, rhs: TimeOfDay) -> Bool { lhs.minutes < rhs.minutes }

    public init(from decoder: Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        let parts = text.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                                                    debugDescription: "Expected HH:mm, got \(text)"))
        }
        self.init(hour: parts[0], minute: parts[1])
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(text)
    }
}

/// Classes are only shown between these dates (inclusive).
public struct Semester: Codable, Hashable, Sendable {
    public var start: Date
    public var end: Date

    public init(start: Date, end: Date) {
        self.start = start; self.end = end
    }

    public func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: date)
        return day >= calendar.startOfDay(for: start) && day <= calendar.startOfDay(for: end)
    }
}

/// A class that repeats every week, e.g. "Lecture, Monday 10:15–12:00, room 101".
public struct ClassSlot: Codable, Identifiable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case lecture, practical, lab
    }

    public var id: UUID
    public var kind: Kind
    /// Calendar weekday: 1 = Sunday, 2 = Monday … 7 = Saturday.
    public var weekday: Int
    public var start: TimeOfDay
    public var end: TimeOfDay
    public var room: String

    public init(id: UUID = UUID(), kind: Kind, weekday: Int, start: TimeOfDay, end: TimeOfDay, room: String = "") {
        self.id = id; self.kind = kind; self.weekday = weekday
        self.start = start; self.end = end; self.room = room
    }
}

/// A one-off change to a single occurrence of a class.
public struct ClassChange: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var slotID: UUID
    /// The day (DayKey) the class would normally take place.
    public var day: String
    public var isCancelled: Bool
    /// Moved to another day (DayKey); nil = same day.
    public var newDay: String?
    public var newStart: TimeOfDay?
    public var newEnd: TimeOfDay?
    public var newRoom: String?
    public var note: String

    public init(id: UUID = UUID(), slotID: UUID, day: String, isCancelled: Bool = false,
                newDay: String? = nil, newStart: TimeOfDay? = nil, newEnd: TimeOfDay? = nil,
                newRoom: String? = nil, note: String = "") {
        self.id = id; self.slotID = slotID; self.day = day; self.isCancelled = isCancelled
        self.newDay = newDay; self.newStart = newStart; self.newEnd = newEnd
        self.newRoom = newRoom; self.note = note
    }
}

/// One concrete class on one day, with any change already applied.
public struct ClassSession: Identifiable, Hashable, Sendable {
    public enum Status: Hashable, Sendable { case regular, changed, cancelled }

    public var subjectID: UUID
    public var subjectName: String
    public var slot: ClassSlot
    /// The day the class normally takes place.
    public var originalDay: String
    /// The day it actually takes place.
    public var day: String
    public var start: TimeOfDay
    public var end: TimeOfDay
    public var room: String
    public var status: Status
    public var note: String

    public var id: String { "\(slot.id.uuidString)-\(originalDay)" }
}

extension AppData {
    /// All classes on the given day, sorted by start time, with one-off changes applied.
    /// Cancelled classes are included (status `.cancelled`) so the UI can show them.
    /// Only the current semester's subjects (finished semesters don't show on Today).
    public func classes(on date: Date, calendar: Calendar = .current) -> [ClassSession] {
        classes(on: date, among: activeSubjects, calendar: calendar)
    }

    /// Classes of the given subjects; each subject only within its own semester's dates.
    func classes(on date: Date, among subjects: [Subject], calendar: Calendar = .current) -> [ClassSession] {
        let dayKey = DayKey.make(date, calendar: calendar)
        let weekday = calendar.component(.weekday, from: date)
        var result: [ClassSession] = []

        for subject in subjects where semesterDates(of: subject)?.contains(date, calendar: calendar) ?? true {
            for slot in subject.slots where slot.weekday == weekday {
                let change = classChange(slotID: slot.id, day: dayKey)
                if let change, !change.isCancelled, let newDay = change.newDay, newDay != dayKey {
                    continue // moved to another day
                }
                result.append(session(subject: subject, slot: slot, originalDay: dayKey, change: change))
            }
        }

        // Classes moved here from another day.
        let ids = Set(subjects.map(\.id))
        for change in classChanges
        where change.newDay == dayKey && change.day != dayKey && !change.isCancelled {
            guard let (subject, slot) = subjectAndSlot(slotID: change.slotID), ids.contains(subject.id) else { continue }
            result.append(session(subject: subject, slot: slot, originalDay: change.day, change: change))
        }

        return result.sorted { ($0.start, $0.subjectName) < ($1.start, $1.subjectName) }
    }

    /// Deadlines due on the given day, sorted by time.
    public func deadlines(on date: Date, calendar: Calendar = .current) -> [Deadline] {
        deadlines.filter { calendar.isDate($0.date, inSameDayAs: date) }.sorted { $0.date < $1.date }
    }

    public func classChange(slotID: UUID, day: String) -> ClassChange? {
        classChanges.first { $0.slotID == slotID && $0.day == day }
    }

    /// Adds the change, replacing any existing change for the same class and day.
    public mutating func setClassChange(_ change: ClassChange) {
        classChanges.removeAll { $0.slotID == change.slotID && $0.day == change.day }
        classChanges.append(change)
    }

    public mutating func removeClassChange(slotID: UUID, day: String) {
        classChanges.removeAll { $0.slotID == slotID && $0.day == day }
    }

    func subjectAndSlot(slotID: UUID) -> (Subject, ClassSlot)? {
        for subject in subjects {
            if let slot = subject.slots.first(where: { $0.id == slotID }) { return (subject, slot) }
        }
        return nil
    }

    private func session(subject: Subject, slot: ClassSlot, originalDay: String, change: ClassChange?) -> ClassSession {
        let status: ClassSession.Status =
            if let change { change.isCancelled ? .cancelled : .changed } else { .regular }
        return ClassSession(
            subjectID: subject.id,
            subjectName: subject.name,
            slot: slot,
            originalDay: originalDay,
            day: change?.newDay ?? originalDay,
            start: change?.newStart ?? slot.start,
            end: change?.newEnd ?? slot.end,
            room: change?.newRoom ?? slot.room,
            status: status,
            note: change?.note ?? ""
        )
    }
}
