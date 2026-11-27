import Foundation

extension Subject {
    /// The grade the points give once everything is graded and the subject is passed.
    /// Offered as a suggestion for the final grade.
    public var gradeFromPoints: Int? {
        guard !parts.isEmpty, totalOpen == 0, passStatus == .passed else { return nil }
        return currentGrade
    }

    /// Passed means a final grade of 6 or more is entered.
    public var isPassed: Bool { (finalGrade ?? 0) >= 6 }
}

/// Totals over all subjects for the Uni tab.
public struct GradeSummary: Hashable, Sendable {
    /// ECTS-weighted average of the final grades. Nil when nothing counts yet.
    public var average: Double?
    /// Plain average of the final grades, for subjects without ECTS too.
    public var simpleAverage: Double?
    public var ectsEarned: Double
    public var ectsTotal: Double
    public var passedCount: Int
    public var subjectCount: Int
    /// Passed subjects without ECTS: they're left out of the weighted average.
    public var passedWithoutECTS: [String]
}

extension AppData {
    /// Over all semesters (the degree average).
    public var gradeSummary: GradeSummary { gradeSummary(of: subjects) }

    public func gradeSummary(semester id: UUID) -> GradeSummary { gradeSummary(of: subjects(in: id)) }

    public func gradeSummary(of subjects: [Subject]) -> GradeSummary {
        let passed = subjects.filter(\.isPassed)
        let weighted = passed.compactMap { s -> (grade: Double, ects: Double)? in
            guard let g = s.finalGrade, let e = s.ects, e > 0 else { return nil }
            return (Double(g), e)
        }
        let weight = weighted.reduce(0) { $0 + $1.ects }
        let grades = passed.compactMap(\.finalGrade)
        return GradeSummary(
            average: weight > 0 ? weighted.reduce(0) { $0 + $1.grade * $1.ects } / weight : nil,
            simpleAverage: grades.isEmpty ? nil : Double(grades.reduce(0, +)) / Double(grades.count),
            ectsEarned: passed.reduce(0) { $0 + ($1.ects ?? 0) },
            ectsTotal: subjects.reduce(0) { $0 + ($1.ects ?? 0) },
            passedCount: passed.count,
            subjectCount: subjects.count,
            passedWithoutECTS: passed.filter { ($0.ects ?? 0) <= 0 }.map(\.name))
    }
}
