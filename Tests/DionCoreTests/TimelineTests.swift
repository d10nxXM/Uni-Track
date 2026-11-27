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

private func event(_ title: String, _ from: (Int, Int), _ to: (Int, Int), day: Int = 30) -> AgendaEntry {
    .event(Event(title: title, start: at(day, from.0, from.1), end: at(day, to.0, to.1)))
}

private func columns(_ t: DayTimeline) -> [String: [Int]] {
    Dictionary(uniqueKeysWithValues: t.blocks.map { b -> (String, [Int]) in
        guard case .event(let e) = b.entry else { return ("?", []) }
        return (e.title, [b.column, b.columns])
    })
}

@Test func separateBlocksUseFullWidth() {
    let t = TimelineLayout.make(agenda: [event("A", (9, 0), (10, 0)), event("B", (10, 0), (11, 30))],
                                on: at(30, 12), calendar: cal)
    #expect(columns(t) == ["A": [0, 1], "B": [0, 1]]) // touching isn't overlapping
    #expect(t.blocks.map(\.start) == [540, 600])
    #expect(t.firstHour == 8 && t.lastHour == 18)
}

@Test func overlappingBlocksSitSideBySide() {
    // A overlaps B, B overlaps C, but A and C don't: one group of two columns, C reuses A's column.
    let t = TimelineLayout.make(agenda: [event("A", (9, 0), (10, 0)), event("B", (9, 30), (11, 0)),
                                         event("C", (10, 0), (12, 0)), event("D", (13, 0), (14, 0))],
                                on: at(30, 12), calendar: cal)
    #expect(columns(t) == ["A": [0, 2], "B": [1, 2], "C": [0, 2], "D": [0, 1]])
}

@Test func threeAtOnceGetThreeColumns() {
    let t = TimelineLayout.make(agenda: [event("A", (9, 0), (12, 0)), event("B", (9, 0), (10, 0)),
                                         event("C", (9, 30), (11, 0))],
                                on: at(30, 12), calendar: cal)
    #expect(columns(t) == ["A": [0, 3], "B": [1, 3], "C": [2, 3]]) // longest first
}

@Test func gridGrowsForEarlyAndLateItems() {
    let reminder = Reminder(title: "Call", date: at(30, 21, 15))
    let t = TimelineLayout.make(agenda: [event("Early", (6, 45), (7, 30)), .reminder(reminder)],
                                on: at(30, 12), calendar: cal)
    #expect(t.firstHour == 6 && t.lastHour == 22)
    #expect(t.markers.map(\.minute) == [21 * 60 + 15])
    #expect(t.blocks.count == 1)
}

@Test func planPastMidnightIsCutAtTheBottom() {
    let party = AgendaEntry.event(Event(title: "Party", start: at(30, 22), end: at(31, 2)))
    let t = TimelineLayout.make(agenda: [party], on: at(30, 12), calendar: cal)
    #expect(t.blocks.first?.end == 24 * 60)
    #expect(t.lastHour == 24)
}

@Test func veryShortBlocksGetMinimumHeight() {
    let t = TimelineLayout.make(agenda: [event("Quick", (9, 0), (9, 5))], on: at(30, 12), calendar: cal)
    #expect(t.blocks.first?.end == 9 * 60 + TimelineLayout.minimumMinutes)
}
