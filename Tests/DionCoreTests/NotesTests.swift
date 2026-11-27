import Foundation
import Testing
@testable import DionCore

@Test func markdownBlocks() {
    let text = """
    # Lecture 3
    Intro text
    with **two** lines

    ## TCP
    - handshake
      - SYN, ACK
    1. first
    2) second
    - [ ] learn flags
    - [x] read chapter
    > Remember this
    > on the exam
    ---
    ```
    let x = 1

    print(x)
    ```
    #not a heading
    """
    #expect(Markdown.blocks(text) == [
        .heading(level: 1, text: "Lecture 3"),
        .paragraph("Intro text\nwith **two** lines"),
        .heading(level: 2, text: "TCP"),
        .bullet(text: "handshake", indent: 0),
        .bullet(text: "SYN, ACK", indent: 1),
        .numbered(number: 1, text: "first", indent: 0),
        .numbered(number: 2, text: "second", indent: 0),
        .task(isDone: false, text: "learn flags", indent: 0, line: 9),
        .task(isDone: true, text: "read chapter", indent: 0, line: 10),
        .quote("Remember this\non the exam"),
        .rule,
        .code("let x = 1\n\nprint(x)"),
        .paragraph("#not a heading"),
    ])
}

@Test func unclosedCodeFenceRunsToTheEnd() {
    #expect(Markdown.blocks("```\na\n# b") == [.code("a\n# b")])
}

@Test func toggleTaskOnlyChangesThatLine() {
    let text = "Todo\n- [ ] one\n- [x] two\nplain [ ] text"
    #expect(Markdown.toggleTask(in: text, line: 1) == "Todo\n- [x] one\n- [x] two\nplain [ ] text")
    #expect(Markdown.toggleTask(in: text, line: 2) == "Todo\n- [ ] one\n- [ ] two\nplain [ ] text")
    #expect(Markdown.toggleTask(in: text, line: 3) == text) // not a list item
    #expect(Markdown.toggleTask(in: text, line: 9) == text)
}

@Test func filterNotesBySubjectAndSearch() {
    let networks = Subject(name: "Networks")
    var data = AppData()
    data.subjects = [networks]
    data.notes = [
        Note(title: "Git", body: "git stash", createdAt: Date(timeIntervalSince1970: 1)),
        Note(title: "Lecture 1", body: "OSI model", createdAt: Date(timeIntervalSince1970: 2), subjectID: networks.id),
        Note(title: "Lecture 2", body: "TCP", createdAt: Date(timeIntervalSince1970: 3), subjectID: networks.id),
    ]
    #expect(data.notes().map(\.title) == ["Lecture 2", "Lecture 1", "Git"])
    #expect(data.notes(filter: .subject(networks.id)).map(\.title) == ["Lecture 2", "Lecture 1"])
    #expect(data.notes(filter: .unfiled).map(\.title) == ["Git"])
    #expect(data.notes(matching: "osi").map(\.title) == ["Lecture 1"])
    #expect(data.notes(matching: "networks").count == 2) // subject name is searched too
    #expect(data.notes(matching: "tcp", filter: .unfiled).isEmpty)
}

@Test func oldNoteWithoutSubjectStillLoads() throws {
    let json = #"{"id":"3A2B3C4D-1111-2222-3333-444455556666","title":"Git","body":"x","tags":[],"createdAt":"2026-11-27T01:00:00Z"}"#
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let note = try decoder.decode(Note.self, from: Data(json.utf8))
    #expect(note.subjectID == nil && note.title == "Git")
}

@Test func notePerClassSession() throws {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Sarajevo")!
    let lecture = ClassSlot(kind: .lecture, weekday: 2, start: TimeOfDay(hour: 10), end: TimeOfDay(hour: 12))
    var data = AppData()
    data.subjects = [Subject(name: "Networks", slots: [lecture])]
    let monday = cal.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 9))!
    // Moved to Tuesday: the note keeps the original day as its key but is titled with the real day.
    data.setClassChange(ClassChange(slotID: lecture.id, day: "2026-11-30", newDay: "2026-12-01"))
    let tuesday = cal.date(byAdding: .day, value: 1, to: monday)!
    let session = try #require(data.classes(on: tuesday, calendar: cal).first)

    let note = data.newNote(for: session, calendar: cal)
    #expect(note.title == "Networks – Lecture, 1 Dec")
    #expect(note.subjectID == data.subjects[0].id && note.classDay == "2026-11-30" && note.isClassNote)

    data.notes = [note, Note(title: "Other", body: "x")]
    #expect(data.notes(for: session).map(\.id) == [note.id])
    #expect(data.notes(filter: .subject(data.subjects[0].id)).count == 1)
}
