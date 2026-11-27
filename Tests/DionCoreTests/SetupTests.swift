import Foundation
import Testing
@testable import DionCore

private let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Sarajevo")!
    return c
}()

private func at(_ y: Int, _ m: Int, _ d: Int) -> Date {
    cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
}

@Test func suggestedSemesterDates() {
    let winter = Semester.suggested(for: at(2026, 11, 27), calendar: cal)
    #expect(winter.start == at(2026, 10, 1) && winter.end == at(2027, 1, 31))
    let january = Semester.suggested(for: at(2027, 1, 10), calendar: cal)
    #expect(january.start == at(2026, 10, 1))
    let summer = Semester.suggested(for: at(2027, 3, 3), calendar: cal)
    #expect(summer.start == at(2027, 2, 15) && summer.end == at(2027, 6, 15))
}

@Test func setupPromptFollowsProgress() {
    var data = AppData()
    #expect(data.setupPrompt(today: at(2026, 11, 27), calendar: cal) == .start)
    data.startOrUpdateCurrentSemester(number: 5, dates: Semester(start: at(2026, 10, 1), end: at(2027, 1, 31)))
    #expect(data.setupPrompt(today: at(2026, 11, 27), calendar: cal) == .start) // no subjects yet
    data.subjects = [Subject(name: "Networks", semesterID: data.currentSemester?.id)]
    #expect(data.setupPrompt(today: at(2026, 11, 27), calendar: cal) == .resume)
    data.subjects[0].slots = [ClassSlot(kind: .lecture, weekday: 2, start: TimeOfDay(hour: 10), end: TimeOfDay(hour: 12))]
    #expect(data.setupPrompt(today: at(2026, 11, 27), calendar: cal) == nil)
    #expect(data.setupPrompt(today: at(2027, 1, 31), calendar: cal) == nil) // last day still counts
    #expect(data.setupPrompt(today: at(2027, 2, 1), calendar: cal) == .finish)
    data.finishCurrentSemester()
    #expect(data.setupPrompt(today: at(2027, 2, 1), calendar: cal) == .next)
}

@Test func weekTemplateSummary() {
    var data = AppData()
    data.subjects = [
        Subject(name: "A", slots: [ClassSlot(kind: .lecture, weekday: 2, start: TimeOfDay(hour: 10), end: TimeOfDay(hour: 12)),
                                   ClassSlot(kind: .lab, weekday: 4, start: TimeOfDay(hour: 8), end: TimeOfDay(hour: 9, minute: 30))]),
        Subject(name: "B", slots: [ClassSlot(kind: .practical, weekday: 2, start: TimeOfDay(hour: 8), end: TimeOfDay(hour: 9))]),
        Subject(name: "C"),
    ]
    let week = data.weekTemplate
    #expect(week.subjects == 3 && week.classes == 3 && week.minutes == 120 + 90 + 60)
    #expect(week.byWeekday[2]?.map(\.slot.start) == [TimeOfDay(hour: 8), TimeOfDay(hour: 10)])
    #expect(week.byWeekday[3] == nil)
    #expect(week.byWeekday[4]?.count == 1)
}
