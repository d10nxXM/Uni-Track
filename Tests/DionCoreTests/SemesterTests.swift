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

private let winter = Semester(start: at(2026, 10, 1), end: at(2027, 1, 31))

@Test func titlesAndSeasons() {
    #expect(SemesterInfo(number: 5, dates: winter).fullTitle(calendar: cal) == "5th semester · Winter 2026/27")
    #expect(SemesterInfo(number: 4, dates: Semester(start: at(2026, 2, 15), end: at(2026, 6, 15)))
        .fullTitle(calendar: cal) == "4th semester · Summer 2026")
    #expect(SemesterInfo(number: nil, dates: nil).fullTitle(calendar: cal) == "Semester")
    #expect([1, 2, 3, 4, 11, 12, 13, 21, 22].map(ordinal) == ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd"])
}

/// A file from before semesters: its dates and all subjects become one current semester without a number.
@Test func oldFileBecomesOneCurrentSemester() throws {
    let json = """
    {"semester": {"start": "2026-10-01T10:00:00Z", "end": "2027-01-31T10:00:00Z"},
     "subjects": [{"id": "1A2B3C4D-1111-2222-3333-444455556666", "name": "Programski Jezici"}]}
    """
    let data = try Storage.decode(Data(json.utf8))
    let current = try #require(data.currentSemester)
    #expect(data.semesters.count == 1 && current.number == nil && !current.isFinished)
    #expect(data.semester != nil)
    #expect(data.subjects[0].semesterID == current.id)
    // Saved again, the old key is gone and the semester stays.
    let again = try Storage.decode(Storage.encode(data))
    #expect(again.semesters == data.semesters)
    let json2 = String(decoding: try Storage.encode(data), as: UTF8.self)
    #expect(!json2.contains(#""semester" :"#))
}

@Test func finishedSemesterLeavesTodayButKeepsHistory() throws {
    var data = AppData()
    data.startOrUpdateCurrentSemester(number: 5, dates: winter)
    let fifth = try #require(data.currentSemester)
    let slot = ClassSlot(kind: .lecture, weekday: 2, start: TimeOfDay(hour: 10), end: TimeOfDay(hour: 12))
    var pj = Subject(name: "Programski Jezici", slots: [slot],
                     parts: [GradePart(name: "Final", maxPoints: 100, date: at(2027, 1, 20))],
                     ects: 6, semesterID: fifth.id)
    pj.finalGrade = 9
    let failed = Subject(name: "Baze podataka", ects: 6, semesterID: fifth.id)
    data.subjects = [pj, failed]
    data.deadlines = [Deadline(subjectID: pj.id, title: "Project", date: at(2027, 1, 10), kind: .homework),
                      Deadline(title: "Visa", date: at(2027, 1, 12), kind: .homework)]
    data.setAttendance(.present, slotID: slot.id, day: "2026-11-30")

    #expect(data.classes(on: at(2026, 11, 30), calendar: cal).count == 1)
    #expect(data.dueItems.count == 3)

    data.finishCurrentSemester()
    #expect(data.currentSemester == nil)
    #expect(data.classes(on: at(2026, 11, 30), calendar: cal).isEmpty)       // gone from Today
    #expect(data.dueItems.map(\.title) == ["Visa"])                         // only the deadline without a subject
    #expect(data.subjects.count == 2)                                       // unpassed stays too
    #expect(data.subjects(in: fifth.id).map(\.name) == ["Programski Jezici", "Baze podataka"])
    // Attendance of a finished semester still counts within its own dates.
    let summary = data.attendanceSummary(of: pj.id, now: at(2027, 3, 1), calendar: cal)
    #expect(summary.present == 1)
    #expect(summary.semesterTotal == 17) // Mondays from 1 Oct 2026 to 31 Jan 2027
    #expect(data.gradeSummary(semester: fifth.id).average == 9)
}

@Test func nextSemesterAndReopen() throws {
    var data = AppData()
    data.startOrUpdateCurrentSemester(number: 5, dates: winter)
    let fifth = try #require(data.currentSemester)
    data.subjects = [Subject(name: "Old", ects: 6, finalGrade: 8, semesterID: fifth.id)]
    data.finishCurrentSemester()
    #expect(data.nextSemesterNumber == 6)

    // Starting the 6th semester; the 5th can't be reopened while it runs.
    data.semester = data.suggestedDates(forNumber: 6, calendar: cal)
    let sixth = try #require(data.currentSemester)
    #expect(sixth.number == 6 && sixth.season(calendar: cal) == "Summer 2027")
    let reopenedWhileRunning = data.reopenSemester(fifth.id)
    #expect(!reopenedWhileRunning)
    data.subjects.append(Subject(name: "New", ects: 5, finalGrade: 10, semesterID: sixth.id))
    #expect(data.activeSubjects.map(\.name) == ["New"])
    // The degree average covers both semesters: (8·6 + 10·5) / 11.
    #expect(abs((data.gradeSummary.average ?? 0) - 98.0 / 11) < 1e-9)

    data.finishCurrentSemester()
    let reopened = data.reopenSemester(fifth.id)
    #expect(reopened)
    #expect(data.currentSemester?.id == fifth.id)
}

@Test func suggestedDatesCountFromAKnownSemester() {
    var data = AppData()
    #expect(data.suggestedDates(forNumber: 4, calendar: cal) == nil) // nothing to count from
    data.startOrUpdateCurrentSemester(number: 5, dates: winter)
    let fourth = data.suggestedDates(forNumber: 4, calendar: cal)
    #expect(fourth?.start == at(2026, 2, 15) && fourth?.end == at(2026, 6, 15))
    let third = data.suggestedDates(forNumber: 3, calendar: cal)
    #expect(third?.start == at(2025, 10, 1) && third?.end == at(2026, 1, 31))
    let seventh = data.suggestedDates(forNumber: 7, calendar: cal)
    #expect(seventh?.start == at(2027, 10, 1))

    let past = data.addPastSemester(number: 4, dates: fourth)
    #expect(past.isFinished && data.currentSemester?.number == 5)
    #expect(data.semestersNewestFirst.map(\.number) == [5, 4])
}
