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
