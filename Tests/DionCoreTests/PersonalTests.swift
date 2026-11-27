import Foundation
import Testing
@testable import DionCore

private let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Sarajevo")!
    return c
}()

private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
    cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

// 2026-11-30 is a Monday.
@Test func agendaMergesClassesEventsAndRemindersByTime() {
    var data = AppData()
    let slot = ClassSlot(kind: .lecture, weekday: 2, start: TimeOfDay(hour: 10), end: TimeOfDay(hour: 12))
    data.subjects = [Subject(name: "Networks", slots: [slot])]
    data.events = [Event(title: "Gym", start: at(2026, 11, 30, 18), end: at(2026, 11, 30, 19, 30)),
                   Event(title: "Other day", start: at(2026, 12, 1, 9), end: at(2026, 12, 1, 10))]
    data.reminders = [Reminder(title: "Call Dad", date: at(2026, 11, 30, 8, 30))]

    let ids = data.agenda(on: at(2026, 11, 30), calendar: cal).map(\.id)
    #expect(ids.count == 3)
    #expect(ids[0].hasPrefix("reminder-"))
    #expect(ids[1].hasPrefix("class-"))
    #expect(ids[2] == "event-\(data.events[0].id.uuidString)")
}

@Test func unfinishedTodosRollOverToToday() {
    var data = AppData()
    data.todos = [
        Todo(title: "Old undone", day: "2026-11-28"),
        Todo(title: "Old done", day: "2026-11-28", isDone: true),
        Todo(title: "Today", day: "2026-11-30"),
        Todo(title: "Tomorrow", day: "2026-12-01"),
    ]
    let now = at(2026, 11, 30, 9)
    #expect(data.todos(on: now, now: now, calendar: cal).map(\.title) == ["Old undone", "Today"])
    // Looking at another day shows only that day's to-dos.
    #expect(data.todos(on: at(2026, 11, 28), now: now, calendar: cal).map(\.title) == ["Old undone", "Old done"])
}

@Test func notificationPlanForDeadline() {
    var data = AppData()
    let subject = Subject(name: "Networks")
    data.subjects = [subject]
    let deadline = Deadline(subjectID: subject.id, title: "Midterm 2", date: at(2026, 12, 10, 10), kind: .colloquium)
    data.deadlines = [deadline]

    // 5 days before: the 1-week alert is already past.
    let plan = data.notificationPlan(now: at(2026, 12, 5, 12), calendar: cal)
    #expect(plan.map(\.date) == [at(2026, 12, 7, 18), at(2026, 12, 9, 18), at(2026, 12, 10, 8)])
    #expect(plan[1].body == "Networks · Colloquium — tomorrow")
    #expect(plan[1].title == "Midterm 2")
}

@Test func notificationPlanSkipsDoneAndPastReminders() {
    var data = AppData()
    let now = at(2026, 11, 30, 12)
    data.reminders = [
        Reminder(title: "Future", date: at(2026, 11, 30, 17)),
        Reminder(title: "Past", date: at(2026, 11, 30, 9)),
        Reminder(title: "Done", date: at(2026, 11, 30, 18), isDone: true),
    ]
    let plan = data.notificationPlan(now: now, calendar: cal)
    #expect(plan.map(\.title) == ["Future"])
    #expect(plan.first?.body == "Reminder")
}

@Test func notificationPlanKeepsSoonestWithinLimit() {
    var data = AppData()
    let now = at(2026, 11, 30, 12)
    data.reminders = (1...10).map { Reminder(title: "R\($0)", date: at(2026, 12, $0, 9)) }.reversed()
    let plan = data.notificationPlan(now: now, calendar: cal, limit: 3)
    #expect(plan.map(\.title) == ["R1", "R2", "R3"])
}

@Test func olderFilesLoadWithoutPersonalItems() throws {
    let json = #"{ "subjects": [], "deadlines": [], "notes": [], "habits": [] }"#
    let url = FileManager.default.temporaryDirectory.appending(path: "dionos-p-\(UUID()).json")
    try Data(json.utf8).write(to: url)
    defer { try? FileManager.default.removeItem(at: url) }
    let data = try Storage(fileURL: url).load()
    #expect(data.events.isEmpty && data.reminders.isEmpty && data.todos.isEmpty)
}
