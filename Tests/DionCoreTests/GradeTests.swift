import Foundation
import Testing
@testable import DionCore

private let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Sarajevo")!
    return c
}()

private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
    cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}

/// Midterm 1 (25), Midterm 2 (25, min 10), Homework (10, as 5 × 2), Final (40). Adds up to 100.
private func breakdown() -> Subject {
    Subject(name: "Networks", parts: [
        GradePart(name: "Midterm 1", maxPoints: 25),
        GradePart(name: "Midterm 2", maxPoints: 25, minPoints: 10),
        GradePart(name: "Homework", maxPoints: 10,
                  items: (1...5).map { GradeItem(name: "Homework \($0)", maxPoints: 2) }),
        GradePart(name: "Final", maxPoints: 40),
    ])
}

@Test func freshBreakdownIsAllOpen() {
    let s = breakdown()
    #expect(s.totalMax == 100)
    #expect(s.totalEarned == 0 && s.totalLost == 0 && s.totalOpen == 100)
    #expect(s.passStatus == .possible)
    #expect(s.currentGrade == 5)
    #expect(s.bestGrade == 10)
    #expect(s.pointsNeededToPass == 50)
}

@Test func enteringPointsLater() {
    var s = breakdown()
    s.parts[0].earned = 18                 // Midterm 1: 18 / 25
    s.parts[2].items[0].earned = 2         // Homework 1: 2 / 2
    s.parts[2].items[1].earned = 1.5       // Homework 2: 1.5 / 2

    #expect(s.parts[0].isGraded)
    #expect(s.parts[0].lostPoints == 7)
    #expect(s.parts[2].earnedPoints == 3.5)
    #expect(s.parts[2].lostPoints == 0.5)
    #expect(s.parts[2].openPoints == 6)
    #expect(!s.parts[2].isGraded)

    #expect(s.totalEarned == 21.5)
    #expect(s.totalLost == 7.5)
    #expect(s.totalOpen == 71)
    #expect(s.bestPossible == 92.5)
    #expect(s.bestGrade == 10)
    #expect(s.nextGrade?.grade == 6)
    #expect(s.nextGrade?.pointsMissing == 28.5)
}

@Test func subItemsAreCappedAtPartMax() {
    var part = GradePart(name: "Homework", maxPoints: 5,
                         items: (1...3).map { GradeItem(name: "H\($0)", maxPoints: 2, earned: 2) })
    #expect(part.earnedPoints == 5) // 6 earned, capped at 5
    #expect(part.lostPoints == 0)
    #expect(part.openPoints == 0)
    // Items not added yet still count as open.
    part.items = [GradeItem(name: "H1", maxPoints: 2, earned: 1)]
    #expect(part.earnedPoints == 1 && part.lostPoints == 1 && part.openPoints == 3)
}

@Test func missedMinimumMeansCannotPass() {
    var s = breakdown()
    s.parts[1].earned = 8 // Midterm 2 needs at least 10
    #expect(s.parts[1].minimumMissed)
    #expect(s.partsMissingMinimum.map(\.name) == ["Midterm 2"])
    #expect(s.passStatus == .notPossible)
    #expect(s.bestGrade == 5)
    #expect(s.nextGrade == nil)
}

@Test func passedWithGrade() {
    var s = breakdown()
    s.parts[0].earned = 20
    s.parts[1].earned = 15
    s.parts[2].items = (1...5).map { GradeItem(name: "H\($0)", maxPoints: 2, earned: 2) }
    s.parts[3].earned = 30
    #expect(s.totalEarned == 75)
    #expect(s.passStatus == .passed)
    #expect(s.currentGrade == 8)
    #expect(s.bestGrade == 8) // nothing open anymore
    #expect(s.nextGrade == nil)
}

@Test func notPossibleWhenTooManyPointsLost() {
    var s = Subject(name: "X", parts: [GradePart(name: "Final", maxPoints: 100, earned: 40)])
    #expect(s.passStatus == .notPossible)
    s.parts[0].earned = 50
    #expect(s.passStatus == .passed && s.currentGrade == 6)
}

@Test func gradeScale() {
    #expect(GradeScale.grade(for: 49.5) == 5)
    #expect(GradeScale.grade(for: 50) == 6)
    #expect(GradeScale.grade(for: 69.9) == 7)
    #expect(GradeScale.grade(for: 90) == 10)
    #expect(GradeScale.grade(for: 100) == 10)
    #expect(GradeScale.nextThreshold(after: 72)?.grade == 9)
    #expect(GradeScale.nextThreshold(after: 95) == nil)
}

@Test func datedPartsAndItemsAreDueUntilGraded() {
    var s = breakdown()
    s.parts[0].date = at(2026, 12, 10)
    s.parts[2].items[0].date = at(2026, 12, 5)
    var data = AppData()
    data.subjects = [s]
    data.deadlines = [Deadline(title: "Project", date: at(2026, 12, 20), kind: .homework)]

    #expect(data.dueItems.map(\.title) == ["Homework 1", "Midterm 1", "Project"])
    #expect(data.dueItems[0].label == "Homework")
    #expect(data.dueItems[1].label == nil)
    #expect(data.dueItems(on: at(2026, 12, 10), calendar: cal).map(\.title) == ["Midterm 1"])

    // Once graded, it's no longer due.
    data.subjects[0].parts[0].earned = 20
    data.subjects[0].parts[2].items[0].earned = 2
    #expect(data.dueItems.map(\.title) == ["Project"])
}

@Test func datedPartGetsDeadlineNotifications() {
    var data = AppData()
    var s = Subject(name: "Networks", parts: [GradePart(name: "Midterm 1", maxPoints: 25, date: at(2026, 12, 10, 10))])
    s.parts[0].notes = StudyNotes(text: "Chapters 1–4", topics: [Topic(title: "TCP")])
    data.subjects = [s]
    let plan = data.notificationPlan(now: at(2026, 12, 8, 12), calendar: cal)
    #expect(plan.map(\.date) == [at(2026, 12, 9, 18), at(2026, 12, 10, 8)])
    #expect(plan[0].title == "Midterm 1")
    #expect(plan[0].body == "Networks — tomorrow")
}

@Test func studyNotesRoundTrip() throws {
    var s = breakdown()
    s.notes = StudyNotes(text: "Syllabus", topics: [Topic(title: "OSI model", isDone: true), Topic(title: "TCP")])
    s.parts[0].notes = StudyNotes(text: "Chapters 1–4")
    #expect(s.notes.learnedCount == 1)

    var data = AppData()
    data.subjects = [s]
    let url = FileManager.default.temporaryDirectory.appending(path: "dionos-g-\(UUID()).json")
    defer { try? FileManager.default.removeItem(at: url) }
    try Storage(fileURL: url).save(data)
    let json = try String(contentsOf: url, encoding: .utf8)
    #expect(!json.contains("\"scores\"")) // old field isn't written anymore
    #expect(try Storage(fileURL: url).load().subjects == data.subjects)
}
