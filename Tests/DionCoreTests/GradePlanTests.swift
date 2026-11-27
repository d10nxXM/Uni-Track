import Foundation
import Testing
@testable import DionCore

/// Midterm 1 (25) graded 18, Midterm 2 (25, min 10), Final (50).
private func subject() -> Subject {
    Subject(name: "Networks", parts: [
        GradePart(name: "Midterm 1", maxPoints: 25, earned: 18),
        GradePart(name: "Midterm 2", maxPoints: 25, minPoints: 10),
        GradePart(name: "Final", maxPoints: 50),
    ])
}

@Test func sameShareOfEachOpenPart() {
    let plan = subject().plan(for: 8) // 70 points: 52 more of 75 open
    #expect(plan.outcome == .possible)
    #expect(plan.pointsNeeded == 52)
    #expect(abs(plan.share - 52.0 / 75) < 1e-6)
    #expect(plan.targets.map(\.name) == ["Midterm 2", "Final"])
    #expect(plan.targets.map(\.needed) == [17.5, 35]) // 17.33 → 17.5, 34.67 → 35
}

@Test func minimumIsRespected() {
    // With Midterm 1 at 25/25, a 6 needs 25 more of 75. An even third would be 8.33 on Midterm 2,
    // below its minimum of 10, so Midterm 2 gets 10 and the Final covers the rest.
    var s = subject()
    s.parts[0].earned = 25
    let plan = s.plan(for: 6)
    #expect(plan.targets.first { $0.name == "Midterm 2" }?.needed == 10)
    let final = try! #require(plan.targets.first { $0.name == "Final" })
    #expect(final.needed == 15) // 10 + 15 = 25
}

@Test func reachedAndImpossible() {
    var s = subject()
    s.parts[1].earned = 20
    s.parts[2].earned = 40          // 78 points, everything graded
    #expect(s.plan(for: 8).outcome == .reached)
    #expect(s.plan(for: 9).outcome == .impossible)

    var t = subject()
    t.parts[1].earned = 5           // minimum of 10 missed
    #expect(t.plan(for: 6).outcome == .impossible)
}

@Test func reachedPointsButMinimumStillOpen() {
    let s = Subject(name: "X", parts: [GradePart(name: "Project", maxPoints: 60, earned: 60),
                                       GradePart(name: "Exam", maxPoints: 40, minPoints: 15)])
    let plan = s.plan(for: 6) // 60 ≥ 50 already, but the exam minimum is still needed
    #expect(plan.outcome == .possible)
    #expect(plan.targets.map(\.needed) == [15])
}

@Test func partlyGradedPartsCountOnlyWhatsOpen() {
    let s = Subject(name: "X", parts: [
        GradePart(name: "Homework", maxPoints: 10,
                  items: (1...5).map { GradeItem(name: "H\($0)", maxPoints: 2, earned: $0 <= 3 ? 2 : nil) }),
        GradePart(name: "Exam", maxPoints: 90),
    ])
    let plan = s.plan(for: 6) // 6 earned, 44 more of 94 open
    let hw = try! #require(plan.targets.first)
    #expect(hw.isPartlyGraded && hw.open == 4)
    #expect(s.suggestedTargetGrade == 6)
}
