import Foundation

/// One semester of study: "5th semester · Winter 2026/27". Subjects belong to one semester.
/// Only one semester is current (not finished); Today, Study and the widget only use its subjects.
public struct SemesterInfo: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    /// Semester of study (1, 2, 3 …). Nil for a semester migrated from an older version until it's set.
    public var number: Int?
    /// Nil when no dates were set (classes then show on every week).
    public var dates: Semester?
    public var isFinished: Bool

    public init(id: UUID = UUID(), number: Int?, dates: Semester?, isFinished: Bool = false) {
        self.id = id; self.number = number; self.dates = dates; self.isFinished = isFinished
    }

    /// "5th semester", or "Semester" while the number isn't set.
    public var title: String {
        number.map { "\(ordinal($0)) semester" } ?? "Semester"
    }

    /// "Winter 2026/27" (starts August–January) or "Summer 2027" (starts February–July). Nil without dates.
    public func season(calendar: Calendar = .current) -> String? {
        guard let dates else { return nil }
        let year = calendar.component(.year, from: dates.start)
        let month = calendar.component(.month, from: dates.start)
        switch month {
        case 8...12: return "Winter \(year)/\(String(format: "%02d", (year + 1) % 100))"
        case 1: return "Winter \(year - 1)/\(String(format: "%02d", year % 100))"
        default: return "Summer \(year)"
        }
    }

    /// "5th semester · Winter 2026/27".
    public func fullTitle(calendar: Calendar = .current) -> String {
        [title, season(calendar: calendar)].compactMap { $0 }.joined(separator: " · ")
    }
}

/// "1st", "2nd", "3rd", "4th" … "11th", "12th", "13th", "21st".
public func ordinal(_ n: Int) -> String {
    let suffix: String
    switch (n % 100, n % 10) {
    case (11...13, _): suffix = "th"
    case (_, 1): suffix = "st"
    case (_, 2): suffix = "nd"
    case (_, 3): suffix = "rd"
    default: suffix = "th"
    }
    return "\(n)\(suffix)"
}

extension AppData {
    /// The semester in progress (at most one isn't finished).
    public var currentSemester: SemesterInfo? { semesters.first { !$0.isFinished } }

    /// Dates of the current semester. Setting it updates the current semester, or starts a new one.
    public var semester: Semester? {
        get { currentSemester?.dates }
        set {
            if let i = semesters.firstIndex(where: { !$0.isFinished }) {
                semesters[i].dates = newValue
            } else {
                semesters.append(SemesterInfo(number: nextSemesterNumber, dates: newValue))
            }
        }
    }

    /// Subjects of the current semester (plus any not assigned to a semester).
    public var activeSubjects: [Subject] {
        let current = currentSemester?.id
        return subjects.filter { $0.semesterID == nil || $0.semesterID == current }
    }

    public func subjects(in semesterID: UUID) -> [Subject] {
        subjects.filter { $0.semesterID == semesterID }
    }

    public func semesterInfo(of subject: Subject) -> SemesterInfo? {
        subject.semesterID.flatMap { id in semesters.first { $0.id == id } }
    }

    /// The dates that limit a subject's classes: its own semester's, or the current semester's.
    public func semesterDates(of subject: Subject) -> Semester? {
        subject.semesterID == nil ? semester : semesterInfo(of: subject)?.dates
    }

    /// Semesters newest first: by number, then by start date.
    public var semestersNewestFirst: [SemesterInfo] {
        semesters.sorted {
            (($0.number ?? 0), $0.dates?.start ?? .distantPast) > (($1.number ?? 0), $1.dates?.start ?? .distantPast)
        }
    }

    /// The number after the highest one so far (1 when none is numbered).
    public var nextSemesterNumber: Int {
        (semesters.compactMap(\.number).max() ?? 0) + 1
    }

    // MARK: Changes

    /// Starts a new current semester, or updates the current one.
    public mutating func startOrUpdateCurrentSemester(number: Int?, dates: Semester?) {
        if let i = semesters.firstIndex(where: { !$0.isFinished }) {
            semesters[i].number = number
            semesters[i].dates = dates
        } else {
            semesters.append(SemesterInfo(number: number, dates: dates))
        }
        // Subjects created before any semester existed join the current one.
        if let current = currentSemester?.id {
            for i in subjects.indices where subjects[i].semesterID == nil { subjects[i].semesterID = current }
        }
    }

    /// Finishes the current semester. Its subjects (passed or not) stay in it.
    public mutating func finishCurrentSemester() {
        guard let i = semesters.firstIndex(where: { !$0.isFinished }) else { return }
        let id = semesters[i].id
        for j in subjects.indices where subjects[j].semesterID == nil { subjects[j].semesterID = id }
        semesters[i].isFinished = true
    }

    /// Makes a finished semester current again. Only when no other semester is in progress.
    @discardableResult
    public mutating func reopenSemester(_ id: UUID) -> Bool {
        guard currentSemester == nil, let i = semesters.firstIndex(where: { $0.id == id }) else { return false }
        semesters[i].isFinished = false
        return true
    }

    /// Adds an already finished semester (for grades from before using the app).
    @discardableResult
    public mutating func addPastSemester(number: Int, dates: Semester?) -> SemesterInfo {
        let semester = SemesterInfo(number: number, dates: dates, isFinished: true)
        semesters.append(semester)
        return semester
    }

    /// Likely dates for semester `number`, counted from a numbered semester that has dates:
    /// winter (1 Oct – 31 Jan) and summer (15 Feb – 15 Jun) alternate. Nil without such a semester.
    public func suggestedDates(forNumber number: Int, calendar: Calendar = .current) -> Semester? {
        guard let known = semesters.first(where: { $0.number != nil && $0.dates != nil }),
              let knownNumber = known.number, let knownDates = known.dates else { return nil }
        let month = calendar.component(.month, from: knownDates.start)
        var year = calendar.component(.year, from: knownDates.start)
        var isWinter = (8...12).contains(month) || month == 1
        if month == 1 { year -= 1 }

        var steps = number - knownNumber
        while steps > 0 { // forward: winter Y → summer Y+1 → winter Y+1
            if isWinter { year += 1; isWinter = false } else { isWinter = true }
            steps -= 1
        }
        while steps < 0 { // back: winter Y → summer Y → winter Y-1
            if isWinter { isWinter = false } else { year -= 1; isWinter = true }
            steps += 1
        }
        func date(_ y: Int, _ m: Int, _ d: Int) -> Date? {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))
        }
        if isWinter, let start = date(year, 10, 1), let end = date(year + 1, 1, 31) {
            return Semester(start: start, end: end)
        }
        if !isWinter, let start = date(year, 2, 15), let end = date(year, 6, 15) {
            return Semester(start: start, end: end)
        }
        return nil
    }
}
