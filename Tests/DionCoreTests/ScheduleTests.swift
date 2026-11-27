import Foundation
import Testing
@testable import DionCore

private let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Sarajevo")!
    return c
}()

private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
    cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
}

// 2026-11-30 is a Monday (weekday 2), 2026-12-01 a Tuesday (weekday 3).
private let monday = day(2026, 11, 30)
private let tuesday = day(2026, 12, 1)

private func sampleData() -> (AppData, lecture: ClassSlot, practical: ClassSlot) {
    let lecture = ClassSlot(kind: .lecture, weekday: 2, start: TimeOfDay(hour: 10, minute: 15),
                            end: TimeOfDay(hour: 12), room: "101")
    let practical = ClassSlot(kind: .practical, weekday: 2, start: TimeOfDay(hour: 8),
                              end: TimeOfDay(hour: 9, minute: 30), room: "Lab 2")
    var data = AppData()
    data.subjects = [Subject(name: "Networks", slots: [lecture, practical])]
    return (data, lecture, practical)
}

@Test func classesOnWeekdaySortedByTime() {
    let (data, lecture, practical) = sampleData()
    let classes = data.classes(on: monday, calendar: cal)
    #expect(classes.map(\.slot.id) == [practical.id, lecture.id])
    #expect(classes.allSatisfy { $0.status == .regular })
    #expect(data.classes(on: tuesday, calendar: cal).isEmpty)
}

@Test func noClassesOutsideSemester() {
    var (data, _, _) = sampleData()
    data.semester = Semester(start: day(2026, 10, 1), end: day(2026, 11, 30))
    #expect(data.classes(on: monday, calendar: cal).count == 2) // last day is included
    #expect(data.classes(on: day(2026, 12, 7), calendar: cal).isEmpty)
    #expect(data.classes(on: day(2026, 9, 28), calendar: cal).isEmpty)
}

@Test func cancelledClassStillListedAsCancelled() {
    var (data, lecture, _) = sampleData()
    data.setClassChange(ClassChange(slotID: lecture.id, day: DayKey.make(monday, calendar: cal), isCancelled: true))
    let session = data.classes(on: monday, calendar: cal).first { $0.slot.id == lecture.id }
    #expect(session?.status == .cancelled)
    // The following Monday is unaffected.
    let next = data.classes(on: day(2026, 12, 7), calendar: cal).first { $0.slot.id == lecture.id }
    #expect(next?.status == .regular)
}

@Test func changedTimeAndRoom() {
    var (data, lecture, _) = sampleData()
    data.setClassChange(ClassChange(slotID: lecture.id, day: DayKey.make(monday, calendar: cal),
                                    newStart: TimeOfDay(hour: 7), newEnd: TimeOfDay(hour: 8), newRoom: "A1"))
    let classes = data.classes(on: monday, calendar: cal)
    #expect(classes.first?.slot.id == lecture.id) // now the earliest
    #expect(classes.first?.status == .changed)
    #expect(classes.first?.room == "A1")
    #expect(classes.first?.start == TimeOfDay(hour: 7))
}

@Test func movedToAnotherDay() {
    var (data, lecture, _) = sampleData()
    let mondayKey = DayKey.make(monday, calendar: cal)
    let tuesdayKey = DayKey.make(tuesday, calendar: cal)
    data.setClassChange(ClassChange(slotID: lecture.id, day: mondayKey, newDay: tuesdayKey))

    #expect(!data.classes(on: monday, calendar: cal).contains { $0.slot.id == lecture.id })
    let moved = data.classes(on: tuesday, calendar: cal)
    #expect(moved.count == 1)
    #expect(moved.first?.originalDay == mondayKey)
    #expect(moved.first?.day == tuesdayKey)
    #expect(moved.first?.status == .changed)
}

@Test func setClassChangeReplacesExisting() {
    var (data, lecture, _) = sampleData()
    let key = DayKey.make(monday, calendar: cal)
    data.setClassChange(ClassChange(slotID: lecture.id, day: key, isCancelled: true))
    data.setClassChange(ClassChange(slotID: lecture.id, day: key, newRoom: "B2"))
    #expect(data.classChanges.count == 1)
    data.removeClassChange(slotID: lecture.id, day: key)
    #expect(data.classChanges.isEmpty)
}

@Test func deadlinesOnDay() {
    var data = AppData()
    data.deadlines = [
        Deadline(title: "Later", date: day(2026, 12, 3), kind: .exam),
        Deadline(title: "Monday", date: monday, kind: .homework),
    ]
    #expect(data.deadlines(on: monday, calendar: cal).map(\.title) == ["Monday"])
}

@Test func timeOfDayEncodesAsText() throws {
    let json = try JSONEncoder().encode([TimeOfDay(hour: 9, minute: 5)])
    #expect(String(decoding: json, as: UTF8.self) == #"["09:05"]"#)
    let back = try JSONDecoder().decode([TimeOfDay].self, from: json)
    #expect(back == [TimeOfDay(hour: 9, minute: 5)])
}

@Test func dayKeyRoundTrip() {
    let key = DayKey.make(monday, calendar: cal)
    #expect(key == "2026-11-30")
    #expect(DayKey.date(key, calendar: cal).map { cal.isDate($0, inSameDayAs: monday) } == true)
}

/// A file saved by the first version (no slots, semester or class changes) must still load.
@Test func loadsFileFromFirstVersion() throws {
    let oldJSON = """
    {
      "deadlines" : [ { "date" : "2026-12-07T10:00:00Z", "id" : "0D7F1A54-8B0C-4A5D-9D3E-1C2B3A4D5E6F",
                        "kind" : "colloquium", "subjectID" : "1A2B3C4D-1111-2222-3333-444455556666",
                        "title" : "Kolokvijum 2" } ],
      "habits" : [ { "completedDays" : [ "2026-11-26" ], "id" : "2A2B3C4D-1111-2222-3333-444455556666",
                     "name" : "Trening" } ],
      "notes" : [ { "body" : "git stash", "createdAt" : "2026-11-27T01:00:00Z",
                    "id" : "3A2B3C4D-1111-2222-3333-444455556666", "tags" : [ "git" ], "title" : "Git komande" } ],
      "subjects" : [ { "id" : "1A2B3C4D-1111-2222-3333-444455556666", "name" : "Računarske mreže",
                       "passThreshold" : 50,
                       "scores" : [ { "earned" : 18, "id" : "4A2B3C4D-1111-2222-3333-444455556666",
                                      "max" : 25, "name" : "Kolokvijum 1" } ] } ]
    }
    """
    let url = FileManager.default.temporaryDirectory.appending(path: "dionos-old-\(UUID()).json")
    try Data(oldJSON.utf8).write(to: url)
    defer { try? FileManager.default.removeItem(at: url) }

    let data = try Storage(fileURL: url).load()
    #expect(data.subjects.first?.name == "Računarske mreže")
    // Old scores become graded parts with the same id.
    let part = try #require(data.subjects.first?.parts.first)
    #expect(part.name == "Kolokvijum 1")
    #expect(part.earned == 18 && part.maxPoints == 25)
    #expect(part.id == UUID(uuidString: "4A2B3C4D-1111-2222-3333-444455556666"))
    #expect(data.subjects.first?.notes == StudyNotes())
    #expect(data.subjects.first?.slots == [])
    #expect(data.semester == nil)
    #expect(data.classChanges == [])
    #expect(data.deadlines.count == 1)
    #expect(data.habits.first?.name == "Trening")
    #expect(data.notes.first?.tags == ["git"])
}

@Test func saveAndLoadRoundTrip() throws {
    var (data, lecture, _) = sampleData()
    data.semester = Semester(start: day(2026, 10, 1), end: day(2027, 1, 20))
    data.setClassChange(ClassChange(slotID: lecture.id, day: "2026-11-30", isCancelled: true, note: "Holiday"))

    let url = FileManager.default.temporaryDirectory.appending(path: "dionos-rt-\(UUID()).json")
    defer { try? FileManager.default.removeItem(at: url) }
    let storage = Storage(fileURL: url)
    try storage.save(data)
    let loaded = try storage.load()
    #expect(loaded.subjects == data.subjects)
    #expect(loaded.classChanges == data.classChanges)
    #expect(loaded.semester != nil)
}
