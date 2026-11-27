import Foundation

/// A score from the first version of the app. Only read from old files; becomes a graded `GradePart`.
struct ScoreItem: Codable, Sendable {
    var id: UUID
    var name: String
    var earned: Double
    var max: Double
}

public struct Subject: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var passThreshold: Double
    /// Weekly timetable for this subject.
    public var slots: [ClassSlot]
    /// How the grade is split, e.g. Midterm 1 (25), Midterm 2 (25), Homework (10), Final (40).
    public var parts: [GradePart]
    /// Syllabus and topics to learn for the whole subject.
    public var notes: StudyNotes
    /// ECTS credits of the subject.
    public var ects: Double?
    /// The official grade (6–10) once it's entered in the index. Nil while not passed yet.
    public var finalGrade: Int?
    /// Required attendance in percent (e.g. 80). Nil if attendance isn't required.
    public var attendanceMinimum: Double?
    /// The semester the subject belongs to. Nil only before any semester exists.
    public var semesterID: UUID?

    public init(id: UUID = UUID(), name: String, passThreshold: Double = 50, slots: [ClassSlot] = [],
                parts: [GradePart] = [], notes: StudyNotes = StudyNotes(),
                ects: Double? = nil, finalGrade: Int? = nil, attendanceMinimum: Double? = nil,
                semesterID: UUID? = nil) {
        self.id = id; self.name = name; self.passThreshold = passThreshold
        self.slots = slots; self.parts = parts; self.notes = notes
        self.ects = ects; self.finalGrade = finalGrade; self.attendanceMinimum = attendanceMinimum
        self.semesterID = semesterID
    }

    private enum LegacyKeys: String, CodingKey { case scores }

    // Fields added after the first version are optional when decoding, so older saved files keep loading.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        passThreshold = try c.decodeIfPresent(Double.self, forKey: .passThreshold) ?? 50
        slots = try c.decodeIfPresent([ClassSlot].self, forKey: .slots) ?? []
        notes = try c.decodeIfPresent(StudyNotes.self, forKey: .notes) ?? StudyNotes()
        ects = try c.decodeIfPresent(Double.self, forKey: .ects)
        finalGrade = try c.decodeIfPresent(Int.self, forKey: .finalGrade)
        attendanceMinimum = try c.decodeIfPresent(Double.self, forKey: .attendanceMinimum)
        semesterID = try c.decodeIfPresent(UUID.self, forKey: .semesterID)
        if let parts = try c.decodeIfPresent([GradePart].self, forKey: .parts) {
            self.parts = parts
        } else {
            // First version: scores were name / earned / max, always graded.
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            let scores = try legacy.decodeIfPresent([ScoreItem].self, forKey: .scores) ?? []
            parts = scores.map { GradePart(id: $0.id, name: $0.name, maxPoints: $0.max, earned: $0.earned) }
        }
    }
}

public struct Deadline: Codable, Identifiable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case colloquium, exam, homework
    }

    public var id: UUID
    public var subjectID: UUID?
    public var title: String
    public var date: Date
    public var kind: Kind

    public init(id: UUID = UUID(), subjectID: UUID? = nil, title: String, date: Date, kind: Kind) {
        self.id = id; self.subjectID = subjectID; self.title = title; self.date = date; self.kind = kind
    }

    public func daysLeft(from now: Date = Date(), calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }
}

public struct Note: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var body: String
    public var tags: [String]
    public var createdAt: Date
    /// The subject this note belongs to (lecture notes). Nil for general notes.
    public var subjectID: UUID?
    /// The class session the note was written for: its timetable slot and original day (`DayKey`).
    public var slotID: UUID?
    public var classDay: String?

    public init(id: UUID = UUID(), title: String, body: String, tags: [String] = [],
                createdAt: Date = Date(), subjectID: UUID? = nil, slotID: UUID? = nil, classDay: String? = nil) {
        self.id = id; self.title = title; self.body = body; self.tags = tags
        self.createdAt = createdAt; self.subjectID = subjectID; self.slotID = slotID; self.classDay = classDay
    }
}

public struct Habit: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var completedDays: Set<String>

    public init(id: UUID = UUID(), name: String, completedDays: Set<String> = []) {
        self.id = id; self.name = name; self.completedDays = completedDays
    }

    static func dayKey(_ date: Date, calendar: Calendar) -> String {
        DayKey.make(date, calendar: calendar)
    }

    public func isDone(on date: Date = Date(), calendar: Calendar = .current) -> Bool {
        completedDays.contains(Habit.dayKey(date, calendar: calendar))
    }

    public mutating func toggle(on date: Date = Date(), calendar: Calendar = .current) {
        let key = Habit.dayKey(date, calendar: calendar)
        if completedDays.contains(key) { completedDays.remove(key) } else { completedDays.insert(key) }
    }

    public func streak(asOf date: Date = Date(), calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: date)
        if !isDone(on: day, calendar: calendar) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var count = 0
        while isDone(on: day, calendar: calendar) {
            count += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }
}

public struct AppData: Codable, Sendable {
    public var subjects: [Subject] = []
    public var deadlines: [Deadline] = []
    public var notes: [Note] = []
    public var habits: [Habit] = []
    /// All semesters, current and finished (see Semesters.swift).
    public var semesters: [SemesterInfo] = []
    public var classChanges: [ClassChange] = []
    public var events: [Event] = []
    public var reminders: [Reminder] = []
    public var todos: [Todo] = []
    public var attendance: [Attendance] = []
    public var studySessions: [StudySession] = []
    public var activeFocus: FocusTimer?

    public init() {}

    /// Before semesters existed there was a single `semester` (dates only).
    private enum LegacyKeys: String, CodingKey { case semester }

    // Every field is optional when decoding, so files saved by older versions keep loading.
    // When adding a field, add it here too.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        subjects = try c.decodeIfPresent([Subject].self, forKey: .subjects) ?? []
        deadlines = try c.decodeIfPresent([Deadline].self, forKey: .deadlines) ?? []
        notes = try c.decodeIfPresent([Note].self, forKey: .notes) ?? []
        habits = try c.decodeIfPresent([Habit].self, forKey: .habits) ?? []
        semesters = try c.decodeIfPresent([SemesterInfo].self, forKey: .semesters) ?? []
        classChanges = try c.decodeIfPresent([ClassChange].self, forKey: .classChanges) ?? []
        events = try c.decodeIfPresent([Event].self, forKey: .events) ?? []
        reminders = try c.decodeIfPresent([Reminder].self, forKey: .reminders) ?? []
        todos = try c.decodeIfPresent([Todo].self, forKey: .todos) ?? []
        attendance = try c.decodeIfPresent([Attendance].self, forKey: .attendance) ?? []
        studySessions = try c.decodeIfPresent([StudySession].self, forKey: .studySessions) ?? []
        activeFocus = try c.decodeIfPresent(FocusTimer.self, forKey: .activeFocus)

        // Older files: the single semester and all subjects become one current semester.
        // Its number isn't known, so the app asks for it.
        if !c.contains(.semesters) {
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            let dates = try legacy.decodeIfPresent(Semester.self, forKey: .semester)
            if dates != nil || !subjects.isEmpty {
                let migrated = SemesterInfo(number: nil, dates: dates)
                semesters = [migrated]
                for i in subjects.indices where subjects[i].semesterID == nil { subjects[i].semesterID = migrated.id }
            }
        }
    }
}