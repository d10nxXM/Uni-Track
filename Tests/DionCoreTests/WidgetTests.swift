import Foundation
import Testing
@testable import DionCore

private let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Sarajevo")!
    return c
}()

private func at(_ d: Int, _ h: Int, _ m: Int = 0) -> Date {
    cal.date(from: DateComponents(year: 2026, month: 11, day: d, hour: h, minute: m))!
}

private func december1(_ h: Int) -> Date {
    cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: h))!
}

/// Monday 30 Nov: Networks lecture 10:00–12:00 and lab 14:00–16:00; Tuesday 1 Dec: lecture 08:00–10:00.
private func sample() -> AppData {
    let lecture = ClassSlot(kind: .lecture, weekday: 2, start: TimeOfDay(hour: 10), end: TimeOfDay(hour: 12), room: "101")
    let lab = ClassSlot(kind: .lab, weekday: 2, start: TimeOfDay(hour: 14), end: TimeOfDay(hour: 16))
    let tuesday = ClassSlot(kind: .lecture, weekday: 3, start: TimeOfDay(hour: 8), end: TimeOfDay(hour: 10))
    var data = AppData()
    data.subjects = [Subject(name: "Networks", slots: [lecture, lab, tuesday],
                             parts: [GradePart(name: "Midterm 1", maxPoints: 25, date: at(30, 10))])]
    data.reminders = [Reminder(title: "Call mum", date: at(30, 18)),
                      Reminder(title: "Done one", date: at(30, 19), isDone: true)]
    data.todos = [Todo(title: "Print", day: "2026-11-30")]
    return data
}

@Test func snapshotShowsOngoingThenNext() {
    let snap = sample().widgetSnapshot(now: at(30, 11), calendar: cal)
    #expect(snap.upcoming.map(\.title) == ["Networks", "Networks", "Call mum"])
    #expect(snap.upcoming[0].isNow(at(30, 11)))
    #expect(snap.upcoming[0].subtitle == "Lecture · 101")
    #expect(snap.upcoming[1].start == at(30, 14))
    #expect(snap.due.map(\.title) == ["Midterm 1"])
    #expect(snap.openTodos == 1)
}

@Test func snapshotLooksIntoTheNextDays() {
    let snap = sample().widgetSnapshot(now: at(30, 20), calendar: cal)
    #expect(snap.upcoming.first?.start == december1(8)) // Tuesday's lecture
    #expect(snap.upcoming.allSatisfy { $0.start > at(30, 20) })
    #expect(!snap.upcoming.contains { $0.title == "Done one" })
}

@Test func cancelledClassIsNotUpcoming() {
    var data = sample()
    let lecture = data.subjects[0].slots[0]
    data.setClassChange(ClassChange(slotID: lecture.id, day: "2026-11-30", isCancelled: true))
    #expect(data.widgetSnapshot(now: at(30, 9), calendar: cal).upcoming.first?.start == at(30, 14))
}

@Test func refreshDatesFollowTheDay() {
    let dates = sample().widgetRefreshDates(now: at(30, 11), calendar: cal)
    #expect(Array(dates.prefix(5)) == [at(30, 12), at(30, 14), at(30, 16), at(30, 18), december1(0)])
    #expect(dates.allSatisfy { $0 <= at(30, 11).addingTimeInterval(24 * 3600) })
}

@Test func groupIDFollowsXtoolPrefix() {
    #expect(SharedContainer.groupIDs(bundleID: "XTL-ABC123.com.dion.DionOS")
            == ["group.XTL-ABC123.com.dion.DionOS", "group.com.dion.DionOS"])
    #expect(SharedContainer.groupIDs(bundleID: "XTL-ABC123.com.dion.DionOS.DionWidget").first
            == "group.XTL-ABC123.com.dion.DionOS")
    #expect(SharedContainer.groupIDs(bundleID: "com.dion.DionOS") == ["group.com.dion.DionOS"])
}
