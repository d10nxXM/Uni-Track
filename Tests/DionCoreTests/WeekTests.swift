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

@Test func weekStartsOnMonday() {
    // 2026-12-03 is a Thursday; its week runs Mon 30 Nov – Sun 6 Dec.
    let days = Week.days(containing: at(2026, 12, 3), calendar: cal)
    #expect(days.count == 7)
    #expect(days.first == cal.startOfDay(for: at(2026, 11, 30)))
    #expect(days.last == cal.startOfDay(for: at(2026, 12, 6)))
    // A Sunday belongs to the week before it, not after.
    #expect(Week.days(containing: at(2026, 12, 6), calendar: cal).first == days.first)
}

@Test func weekOverviewCollectsEachDay() {
    let lecture = ClassSlot(kind: .lecture, weekday: 2, start: TimeOfDay(hour: 10, minute: 15),
                            end: TimeOfDay(hour: 12))
    let lab = ClassSlot(kind: .lab, weekday: 4, start: TimeOfDay(hour: 8), end: TimeOfDay(hour: 9, minute: 30))
    var data = AppData()
    data.subjects = [Subject(name: "Networks", slots: [lecture, lab],
                             parts: [GradePart(name: "Midterm 1", maxPoints: 25, date: at(2026, 12, 3, 10))])]
    data.events = [Event(title: "Gym", start: at(2026, 12, 1, 18), end: at(2026, 12, 1, 19))]
    data.todos = [Todo(title: "Print slides", day: "2026-12-02")]
    // Wednesday's lab is cancelled this week.
    data.setClassChange(ClassChange(slotID: lab.id, day: "2026-12-02", isCancelled: true))

    let week = data.weekOverview(containing: at(2026, 12, 3), now: at(2026, 11, 27), calendar: cal)
    #expect(week.map(\.agenda.count) == [1, 1, 1, 0, 0, 0, 0])
    #expect(week[2].classes.isEmpty)   // cancelled class is listed but doesn't count
    #expect(week[2].openTodos == 1)
    #expect(week[3].due.map(\.title) == ["Midterm 1"])
    #expect(week[4].isEmpty)
    #expect(week.classCount == 1)
    #expect(week.classMinutes == 105)
    #expect(week.dueCount == 1)
}
