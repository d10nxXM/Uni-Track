import Foundation

/// Whether you were at one class. Keyed by the class slot and the day it normally takes place,
/// so it stays attached when the class is moved.
public struct Attendance: Codable, Hashable, Sendable {
    public enum Status: String, Codable, Sendable, CaseIterable {
        case present, absent, excused
    }

    public var slotID: UUID
    /// `DayKey` of the class's original day.
    public var day: String
    public var status: Status

    public init(slotID: UUID, day: String, status: Status) {
        self.slotID = slotID; self.day = day; self.status = status
    }
}

/// Attendance for one subject so far.
public struct AttendanceSummary: Hashable, Sendable {
    /// Classes that already took place (cancelled ones don't count).
    public var held: Int
    public var present: Int
    public var absent: Int
    /// Excused absences count neither for nor against you.
    public var excused: Int
    public var unmarked: Int
    /// Classes in the whole semester. Nil when no semester is set.
    public var semesterTotal: Int?
    /// Absences allowed over the whole semester. Nil without a minimum or a semester.
    public var allowedAbsences: Int?

    /// Present out of present + absent, 0–100.
    public var percent: Double? {
        present + absent == 0 ? nil : Double(present) / Double(present + absent) * 100
    }

    /// Absences you can still afford. Negative when you're over the limit.
    public var remainingAbsences: Int? { allowedAbsences.map { $0 - absent } }
}

extension AppData {
    public func attendanceStatus(of session: ClassSession) -> Attendance.Status? {
        attendance.first { $0.slotID == session.slot.id && $0.day == session.originalDay }?.status
    }

    /// Sets or clears (nil) the attendance for one class.
    public mutating func setAttendance(_ status: Attendance.Status?, slotID: UUID, day: String) {
        attendance.removeAll { $0.slotID == slotID && $0.day == day }
        if let status { attendance.append(Attendance(slotID: slotID, day: day, status: status)) }
    }

    /// The subject's classes from the start (semester start, or the first marked class) up to now,
    /// newest first. Cancelled classes are left out; classes later today are not held yet.
    public func heldClasses(of subjectID: UUID, now: Date = Date(), calendar: Calendar = .current) -> [ClassSession] {
        guard let start = attendanceStart(of: subjectID, calendar: calendar) else { return [] }
        let today = calendar.startOfDay(for: now)
        let nowTime = TimeOfDay(now, calendar: calendar)
        return sessions(of: subjectID, from: start, through: today, calendar: calendar)
            .filter { !(calendar.isDate(DayKey.date($0.day, calendar: calendar) ?? today, inSameDayAs: today)
                        && $0.start > nowTime) }
            .reversed()
    }

    public func attendanceSummary(of subjectID: UUID, now: Date = Date(),
                                  calendar: Calendar = .current) -> AttendanceSummary {
        let held = heldClasses(of: subjectID, now: now, calendar: calendar)
        var counts: [Attendance.Status: Int] = [:]
        for session in held {
            if let status = attendanceStatus(of: session) { counts[status, default: 0] += 1 }
        }
        let marked = counts.values.reduce(0, +)

        var total: Int?
        if let subject = subjects.first(where: { $0.id == subjectID }), let dates = semesterDates(of: subject) {
            total = sessions(of: subjectID, from: dates.start, through: dates.end, calendar: calendar).count
        }
        var allowed: Int?
        if let total, let minimum = subjects.first(where: { $0.id == subjectID })?.attendanceMinimum {
            // Rounded down: missing a fraction of a class over the limit already fails it.
            allowed = Int((Double(total) * (1 - minimum / 100) + 1e-9).rounded(.down))
        }
        return AttendanceSummary(held: held.count, present: counts[.present] ?? 0, absent: counts[.absent] ?? 0,
                                 excused: counts[.excused] ?? 0, unmarked: held.count - marked,
                                 semesterTotal: total, allowedAbsences: allowed)
    }

    // MARK: Helpers

    private func attendanceStart(of subjectID: UUID, calendar: Calendar) -> Date? {
        guard let subject = subjects.first(where: { $0.id == subjectID }) else { return nil }
        if let dates = semesterDates(of: subject) { return calendar.startOfDay(for: dates.start) }
        let slotIDs = Set(subject.slots.map(\.id))
        return attendance.filter { slotIDs.contains($0.slotID) }
            .compactMap { DayKey.date($0.day, calendar: calendar) }
            .min()
            .map { calendar.startOfDay(for: $0) }
    }

    /// Non-cancelled classes of a subject on each day in the range, oldest first.
    private func sessions(of subjectID: UUID, from start: Date, through end: Date,
                          calendar: Calendar) -> [ClassSession] {
        // Works for subjects of finished semesters too.
        let subject = subjects.filter { $0.id == subjectID }
        var result: [ClassSession] = []
        var day = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        while day <= last {
            result += classes(on: day, among: subject, calendar: calendar)
                .filter { $0.status != .cancelled }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }
}
