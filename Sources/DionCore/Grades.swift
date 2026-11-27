import Foundation

/// Something to learn, ticked off when done.
public struct Topic: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var isDone: Bool

    public init(id: UUID = UUID(), title: String, isDone: Bool = false) {
        self.id = id; self.title = title; self.isDone = isDone
    }
}

/// Free text (syllabus, what a test covers) plus a checklist of topics to learn.
public struct StudyNotes: Codable, Hashable, Sendable {
    public var text: String
    public var topics: [Topic]

    public init(text: String = "", topics: [Topic] = []) {
        self.text = text; self.topics = topics
    }

    public var learnedCount: Int { topics.filter(\.isDone).count }
    public var isEmpty: Bool { text.isEmpty && topics.isEmpty }
}

/// A smaller piece of a grade part, e.g. "Homework 3" inside "Homework".
public struct GradeItem: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var maxPoints: Double
    /// nil = not graded yet.
    public var earned: Double?
    public var date: Date?

    public init(id: UUID = UUID(), name: String, maxPoints: Double, earned: Double? = nil, date: Date? = nil) {
        self.id = id; self.name = name; self.maxPoints = maxPoints; self.earned = earned; self.date = date
    }
}

/// One part of a subject's grade, e.g. "Midterm 1, max 25". Entered at the start of the semester;
/// the points are filled in later.
public struct GradePart: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var maxPoints: Double
    /// Points for a part without sub-items. nil = not graded yet.
    public var earned: Double?
    /// Minimum needed on this part, if any.
    public var minPoints: Double?
    /// When it takes place / is due. Shown on Today as a deadline until it's graded.
    public var date: Date?
    public var notes: StudyNotes
    /// Optional sub-items. When present, the part's points are their sum, capped at `maxPoints`.
    public var items: [GradeItem]

    public init(id: UUID = UUID(), name: String, maxPoints: Double, earned: Double? = nil,
                minPoints: Double? = nil, date: Date? = nil, notes: StudyNotes = StudyNotes(),
                items: [GradeItem] = []) {
        self.id = id; self.name = name; self.maxPoints = maxPoints; self.earned = earned
        self.minPoints = minPoints; self.date = date; self.notes = notes; self.items = items
    }

    public var hasItems: Bool { !items.isEmpty }

    /// Some points have been entered.
    public var hasPoints: Bool {
        hasItems ? items.contains { $0.earned != nil } : earned != nil
    }

    /// Nothing more can be earned on this part.
    public var isGraded: Bool { openPoints == 0 }

    public var earnedPoints: Double {
        if hasItems {
            return Swift.min(maxPoints, items.compactMap(\.earned).reduce(0, +))
        }
        return earned ?? 0
    }

    /// Points that can no longer be earned (missed on graded items).
    public var lostPoints: Double {
        if hasItems {
            let lost = items.reduce(0.0) { sum, item in
                sum + (item.earned.map { Swift.max(0, item.maxPoints - $0) } ?? 0)
            }
            return Swift.min(lost, Swift.max(0, maxPoints - earnedPoints))
        }
        return earned.map { Swift.max(0, maxPoints - $0) } ?? 0
    }

    /// Points still up for grabs.
    public var openPoints: Double {
        Swift.max(0, maxPoints - earnedPoints - lostPoints)
    }

    /// nil if the part has no minimum.
    public var minimumReached: Bool? {
        minPoints.map { earnedPoints >= $0 }
    }

    /// The minimum can't be reached anymore.
    public var minimumMissed: Bool {
        guard let minPoints else { return false }
        return earnedPoints + openPoints < minPoints
    }
}

/// 50–59 = 6, 60–69 = 7, 70–79 = 8, 80–89 = 9, 90+ = 10, below 50 = 5 (fail).
public enum GradeScale {
    public static let thresholds: [(points: Double, grade: Int)] = [(50, 6), (60, 7), (70, 8), (80, 9), (90, 10)]

    public static func grade(for points: Double) -> Int {
        thresholds.last { points >= $0.points }?.grade ?? 5
    }

    /// The next grade above the given points, if there is one.
    public static func nextThreshold(after points: Double) -> (points: Double, grade: Int)? {
        thresholds.first { points < $0.points }
    }
}

extension Subject {
    public enum PassStatus: Hashable, Sendable { case passed, possible, notPossible }

    public var totalMax: Double { parts.reduce(0) { $0 + $1.maxPoints } }
    public var totalEarned: Double { parts.reduce(0) { $0 + $1.earnedPoints } }
    public var totalLost: Double { parts.reduce(0) { $0 + $1.lostPoints } }
    public var totalOpen: Double { parts.reduce(0) { $0 + $1.openPoints } }
    /// Points if everything still open goes perfectly.
    public var bestPossible: Double { totalEarned + totalOpen }
    public var pointsNeededToPass: Double { Swift.max(0, passThreshold - totalEarned) }

    public var passStatus: PassStatus {
        if bestPossible < passThreshold || parts.contains(where: \.minimumMissed) { return .notPossible }
        if totalEarned >= passThreshold && parts.allSatisfy({ $0.minimumReached ?? true }) { return .passed }
        return .possible
    }

    /// Grade for the points so far (5 until passed).
    public var currentGrade: Int {
        passStatus == .passed ? GradeScale.grade(for: totalEarned) : 5
    }

    /// The best grade that can still be reached (5 if passing isn't possible anymore).
    public var bestGrade: Int {
        passStatus == .notPossible ? 5 : GradeScale.grade(for: bestPossible)
    }

    /// Points missing for the next grade, if that grade is still reachable.
    public var nextGrade: (grade: Int, pointsMissing: Double)? {
        guard passStatus != .notPossible,
              let next = GradeScale.nextThreshold(after: totalEarned),
              next.points <= bestPossible else { return nil }
        return (next.grade, next.points - totalEarned)
    }

    /// Parts whose minimum can't be reached anymore.
    public var partsMissingMinimum: [GradePart] { parts.filter(\.minimumMissed) }
}

/// Anything with a due date shown on Today and notified about: a deadline, or a dated
/// grade part / sub-item that isn't graded yet.
public struct DueItem: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var subjectID: UUID?
    public var title: String
    /// "Exam", or the part name for a sub-item ("Homework"). nil for a grade part itself.
    public var label: String?
    public var date: Date

    public func daysLeft(from now: Date = Date(), calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }
}

extension AppData {
    /// Deadlines plus dated grade parts and sub-items that still have open points, sorted by date.
    /// Due items of the current semester (deadlines without a subject always count).
    public var dueItems: [DueItem] {
        let active = activeSubjects
        let activeIDs = Set(active.map(\.id))
        var items = deadlines.filter { $0.subjectID.map(activeIDs.contains) ?? true }.map {
            DueItem(id: $0.id, subjectID: $0.subjectID, title: $0.title, label: $0.kind.label, date: $0.date)
        }
        for subject in active {
            for part in subject.parts {
                if let date = part.date, !part.hasPoints {
                    items.append(DueItem(id: part.id, subjectID: subject.id, title: part.name, label: nil, date: date))
                }
                for item in part.items {
                    if let date = item.date, item.earned == nil {
                        items.append(DueItem(id: item.id, subjectID: subject.id, title: item.name,
                                             label: part.name, date: date))
                    }
                }
            }
        }
        return items.sorted { $0.date < $1.date }
    }

    public func dueItems(on date: Date, calendar: Calendar = .current) -> [DueItem] {
        dueItems.filter { calendar.isDate($0.date, inSameDayAs: date) }
    }
}
