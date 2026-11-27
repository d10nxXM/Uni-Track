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

@Test func focusTimerProgressAndFinish() throws {
    let pj = Subject(name: "Programski Jezici")
    var data = AppData()
    data.subjects = [pj]
    data.activeFocus = FocusTimer(subjectID: pj.id, start: at(11, 27, 10), plannedMinutes: 25)
    let focus = try #require(data.activeFocus)
    #expect(focus.progress(at: at(11, 27, 10, 5)) == 0.2)
    #expect(focus.remainingSeconds(at: at(11, 27, 10, 5)) == 20 * 60)
    #expect(!focus.isOver(at: at(11, 27, 10, 24)) && focus.isOver(at: at(11, 27, 10, 25)))
    #expect(focus.progress(at: at(11, 27, 11)) == 1) // overtime

    // The end is announced by a notification while it runs.
    #expect(data.notificationPlan(now: at(11, 27, 10, 1), calendar: cal).map(\.id) == ["focus-end"])

    // Overtime counts: finished after 32 minutes.
    let finished = data.finishFocus(at: at(11, 27, 10, 32))
    let session = try #require(finished)
    #expect(session.minutes == 32 && session.subjectID == pj.id)
    #expect(data.activeFocus == nil && data.studySessions.count == 1)
    #expect(data.notificationPlan(now: at(11, 27, 10, 33), calendar: cal).isEmpty)
}

@Test func cancelledRightAwayIsNotSaved() {
    var data = AppData()
    data.activeFocus = FocusTimer(subjectID: nil, start: at(11, 27, 10), plannedMinutes: 25)
    let finished = data.finishFocus(at: at(11, 27, 10, 0))
    #expect(finished == nil)
    #expect(data.studySessions.isEmpty && data.activeFocus == nil)
}

@Test func weeklyStudyTimePerSubject() {
    let a = UUID(), b = UUID()
    var data = AppData()
    data.studySessions = [
        StudySession(subjectID: a, start: at(11, 23, 9), minutes: 50),   // Monday
        StudySession(subjectID: b, start: at(11, 25, 18), minutes: 25),
        StudySession(subjectID: a, start: at(11, 29, 20), minutes: 30),  // Sunday, same week
        StudySession(subjectID: a, start: at(11, 30, 9), minutes: 90),   // next Monday
        StudySession(subjectID: nil, start: at(11, 24, 9), minutes: 10),
    ]
    let week = data.studyTime(inWeekOf: at(11, 27), calendar: cal)
    #expect(week.map(\.minutes) == [80, 25, 10])
    #expect(week.first?.subjectID == a)
}

@Test func studyStreakCountsBackFromTodayOrYesterday() {
    var data = AppData()
    data.studySessions = [25, 26, 27].map { StudySession(subjectID: nil, start: at(11, $0, 10), minutes: 30) }
    #expect(data.studyStreak(now: at(11, 27, 20), calendar: cal) == 3)
    #expect(data.studyStreak(now: at(11, 28, 9), calendar: cal) == 3)   // nothing yet today
    #expect(data.studyStreak(now: at(11, 29, 9), calendar: cal) == 0)   // a day missed
}

@Test func upcomingExamsWithTopicsAndStudyTime() {
    var pj = Subject(name: "Programski Jezici", parts: [
        GradePart(name: "Midterm 1", maxPoints: 25, date: at(12, 3, 10)),
        GradePart(name: "Final", maxPoints: 50, date: at(3, 1, 10)),        // too far ahead
    ])
    pj.parts[0].notes.topics = [Topic(title: "Pointers", isDone: true), Topic(title: "Recursion")]
    var data = AppData()
    data.subjects = [pj]
    data.deadlines = [Deadline(subjectID: pj.id, title: "Project", date: at(12, 10), kind: .homework)]
    data.studySessions = [StudySession(subjectID: pj.id, start: at(11, 20), minutes: 120),
                          StudySession(subjectID: pj.id, start: at(9, 1), minutes: 500)] // older than 30 days

    let cards = data.upcomingExams(now: at(11, 27), calendar: cal)
    #expect(cards.map(\.due.title) == ["Midterm 1", "Project"])
    #expect(cards[0].topicsLearned == 1 && cards[0].topicsTotal == 2)
    #expect(cards[0].minutesStudied == 120)
    #expect(cards[1].topicsTotal == 0) // subject has no topics of its own
}

@Test func studyDataRoundTripsAndOldFilesLoad() throws {
    var data = AppData()
    data.studySessions = [StudySession(subjectID: nil, start: at(11, 27), minutes: 45)]
    data.activeFocus = FocusTimer(subjectID: nil, start: at(11, 27, 13), plannedMinutes: 50)
    let back = try Storage.decode(Storage.encode(data))
    #expect(back.studySessions == data.studySessions && back.activeFocus == data.activeFocus)
    let old = try Storage.decode(Data(#"{"subjects":[]}"#.utf8))
    #expect(old.studySessions.isEmpty && old.activeFocus == nil)
    #expect(durationText(minutes: 85) == "1 h 25 min" && durationText(minutes: 45) == "45 min"
            && durationText(minutes: 120) == "2 h")
}
