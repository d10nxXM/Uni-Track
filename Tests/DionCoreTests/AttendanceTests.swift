import Foundation
import Testing
@testable import DionCore

private let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Sarajevo")!
    return c
}()

private func at(_ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
    cal.date(from: DateComponents(year: 2026, month: m, day: d, hour: h, minute: min))!
}

/// Networks: practical every Monday 10:00–12:00. Semester 2 Nov – 13 Dec 2026 = 6 Mondays.
private func setup(minimum: Double? = 80) -> (AppData, Subject, ClassSlot) {
    let slot = ClassSlot(kind: .practical, weekday: 2, start: TimeOfDay(hour: 10), end: TimeOfDay(hour: 12))
    let subject = Subject(name: "Networks", slots: [slot], attendanceMinimum: minimum)
    var data = AppData()
    data.subjects = [subject]
    data.semester = Semester(start: at(11, 2), end: at(12, 13))
    return (data, subject, slot)
}

@Test func heldClassesStopAtNow() {
    let (data, subject, _) = setup()
    // Monday 16 Nov at 09:00: the class that day hasn't started yet.
    let held = data.heldClasses(of: subject.id, now: at(11, 16, 9), calendar: cal)
    #expect(held.map(\.day) == ["2026-11-09", "2026-11-02"]) // newest first
    #expect(data.heldClasses(of: subject.id, now: at(11, 16, 10), calendar: cal).count == 3)
}

@Test func summaryCountsAndAllowance() {
    var (data, subject, slot) = setup()
    data.setAttendance(.present, slotID: slot.id, day: "2026-11-02")
    data.setAttendance(.absent, slotID: slot.id, day: "2026-11-09")
    data.setAttendance(.excused, slotID: slot.id, day: "2026-11-16")
    let s = data.attendanceSummary(of: subject.id, now: at(11, 24), calendar: cal)
    #expect(s.held == 4 && s.present == 1 && s.absent == 1 && s.excused == 1 && s.unmarked == 1)
    #expect(s.percent == 50)
    #expect(s.semesterTotal == 6)
    #expect(s.allowedAbsences == 1)      // 20 % of 6 = 1.2 → 1
    #expect(s.remainingAbsences == 0)
}

@Test func setAttendanceReplacesAndClears() {
    var (data, _, slot) = setup()
    data.setAttendance(.absent, slotID: slot.id, day: "2026-11-02")
    data.setAttendance(.present, slotID: slot.id, day: "2026-11-02")
    #expect(data.attendance.map(\.status) == [.present])
    data.setAttendance(nil, slotID: slot.id, day: "2026-11-02")
    #expect(data.attendance.isEmpty)
}

@Test func cancelledClassesDontCountAndMovedOnesKeepTheirMark() {
    var (data, subject, slot) = setup()
    data.setClassChange(ClassChange(slotID: slot.id, day: "2026-11-09", isCancelled: true))
    // 16 Nov moved to Wednesday 18 Nov.
    data.setClassChange(ClassChange(slotID: slot.id, day: "2026-11-16", newDay: "2026-11-18"))
    data.setAttendance(.present, slotID: slot.id, day: "2026-11-16")

    let held = data.heldClasses(of: subject.id, now: at(11, 20), calendar: cal)
    #expect(held.map(\.day) == ["2026-11-18", "2026-11-02"])
    #expect(data.attendanceStatus(of: held[0]) == .present)
    #expect(data.attendanceSummary(of: subject.id, now: at(11, 20), calendar: cal).semesterTotal == 5)
}

@Test func withoutSemesterCountingStartsAtFirstMark() {
    var (data, subject, slot) = setup(minimum: nil)
    data.semester = nil
    #expect(data.heldClasses(of: subject.id, now: at(11, 24), calendar: cal).isEmpty)
    data.setAttendance(.present, slotID: slot.id, day: "2026-11-09")
    let s = data.attendanceSummary(of: subject.id, now: at(11, 24), calendar: cal)
    #expect(s.held == 3 && s.present == 1 && s.unmarked == 2)
    #expect(s.semesterTotal == nil && s.allowedAbsences == nil)
}

@Test func oldFilesLoadWithoutAttendance() throws {
    let data = try Storage.decode(Data(#"{"subjects":[{"id":"1A2B3C4D-1111-2222-3333-444455556666","name":"X"}]}"#.utf8))
    #expect(data.attendance.isEmpty && data.subjects[0].attendanceMinimum == nil)
}
