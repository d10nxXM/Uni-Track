import Foundation

public struct ScoreItem: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var earned: Double
    public var max: Double

    public init(id: UUID = UUID(), name: String, earned: Double, max: Double) {
        self.id = id; self.name = name; self.earned = earned; self.max = max
    }
}

public struct Subject: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var scores: [ScoreItem]
    public var passThreshold: Double
    /// Weekly timetable for this subject.
    public var slots: [ClassSlot]

    public init(id: UUID = UUID(), name: String, scores: [ScoreItem] = [], passThreshold: Double = 50,
                slots: [ClassSlot] = []) {
        self.id = id; self.name = name; self.scores = scores; self.passThreshold = passThreshold
        self.slots = slots
    }

    // Fields added after the first version are optional when decoding, so older saved files keep loading.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        scores = try c.decodeIfPresent([ScoreItem].self, forKey: .scores) ?? []
        passThreshold = try c.decodeIfPresent(Double.self, forKey: .passThreshold) ?? 50
        slots = try c.decodeIfPresent([ClassSlot].self, forKey: .slots) ?? []
    }

    public var totalEarned: Double { scores.reduce(0) { $0 + $1.earned } }
    public var totalMax: Double { scores.reduce(0) { $0 + $1.max } }
    public var pointsNeededToPass: Double { Swift.max(0, passThreshold - totalEarned) }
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

    public init(id: UUID = UUID(), title: String, body: String, tags: [String] = [], createdAt: Date = Date()) {
        self.id = id; self.title = title; self.body = body; self.tags = tags; self.createdAt = createdAt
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
    public var semester: Semester?
    public var classChanges: [ClassChange] = []
    public var events: [Event] = []
    public var reminders: [Reminder] = []
    public var todos: [Todo] = []

    public init() {}

    // Every field is optional when decoding, so files saved by older versions keep loading.
    // When adding a field, add it here too.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        subjects = try c.decodeIfPresent([Subject].self, forKey: .subjects) ?? []
        deadlines = try c.decodeIfPresent([Deadline].self, forKey: .deadlines) ?? []
        notes = try c.decodeIfPresent([Note].self, forKey: .notes) ?? []
        habits = try c.decodeIfPresent([Habit].self, forKey: .habits) ?? []
        semester = try c.decodeIfPresent(Semester.self, forKey: .semester)
        classChanges = try c.decodeIfPresent([ClassChange].self, forKey: .classChanges) ?? []
        events = try c.decodeIfPresent([Event].self, forKey: .events) ?? []
        reminders = try c.decodeIfPresent([Reminder].self, forKey: .reminders) ?? []
        todos = try c.decodeIfPresent([Todo].self, forKey: .todos) ?? []
    }
}