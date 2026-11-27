import Foundation
import Testing
@testable import DionCore

@Test func ectsWeightedAverage() {
    var data = AppData()
    data.subjects = [
        Subject(name: "Math", ects: 8, finalGrade: 9),
        Subject(name: "Networks", ects: 6, finalGrade: 7),
        Subject(name: "English", ects: 2, finalGrade: 10),
        Subject(name: "Databases", ects: 6),              // not passed yet
    ]
    let summary = data.gradeSummary
    // (9·8 + 7·6 + 10·2) / 16 = 134 / 16
    #expect(summary.average == 8.375)
    #expect(summary.simpleAverage.map { abs($0 - 26.0 / 3) < 0.0001 } == true)
    #expect(summary.ectsEarned == 16)
    #expect(summary.ectsTotal == 22)
    #expect(summary.passedCount == 3 && summary.subjectCount == 4)
    #expect(summary.passedWithoutECTS.isEmpty)
}

@Test func passedSubjectWithoutECTSIsLeftOutOfWeightedAverage() {
    var data = AppData()
    data.subjects = [Subject(name: "Math", ects: 6, finalGrade: 8), Subject(name: "Sport", finalGrade: 10)]
    #expect(data.gradeSummary.average == 8)
    #expect(data.gradeSummary.simpleAverage == 9)
    #expect(data.gradeSummary.passedWithoutECTS == ["Sport"])
}

@Test func noAverageWithoutFinalGrades() {
    var data = AppData()
    data.subjects = [Subject(name: "Math", ects: 6)]
    #expect(data.gradeSummary.average == nil && data.gradeSummary.simpleAverage == nil)
    #expect(data.gradeSummary.ectsEarned == 0 && data.gradeSummary.ectsTotal == 6)
}

@Test func gradeFromPointsOnlyWhenFullyGradedAndPassed() {
    var s = Subject(name: "X", parts: [GradePart(name: "Midterm", maxPoints: 40, earned: 35),
                                       GradePart(name: "Final", maxPoints: 60)])
    #expect(s.gradeFromPoints == nil)        // final still open
    s.parts[1].earned = 40                   // 75 points
    #expect(s.gradeFromPoints == 8)
    s.parts[1].earned = 10                   // 45 points, failed
    #expect(s.gradeFromPoints == nil)
}

@Test func ectsAndFinalGradeRoundTripAndOldFilesLoad() throws {
    let json = #"{"id":"1A2B3C4D-1111-2222-3333-444455556666","name":"Math"}"#
    let old = try JSONDecoder().decode(Subject.self, from: Data(json.utf8))
    #expect(old.ects == nil && old.finalGrade == nil)

    let s = Subject(name: "Math", ects: 7.5, finalGrade: 9)
    let back = try JSONDecoder().decode(Subject.self, from: JSONEncoder().encode(s))
    #expect(back.ects == 7.5 && back.finalGrade == 9)
}
