import Foundation
import Testing
@testable import DionCore

@Test func backupRoundTrip() throws {
    var data = AppData()
    data.subjects = [Subject(name: "Math", ects: 6, finalGrade: 9)]
    data.notes = [Note(title: "A", body: "b"), Note(title: "C", body: "d")]
    let back = try Backup.read(Storage.encode(data))
    #expect(back.subjects == data.subjects)
    #expect(Backup.summary(of: back) == "1 subject, 2 notes")
    #expect(Backup.summary(of: AppData()) == "No data")
}

@Test func otherJSONIsRejected() {
    #expect(throws: BackupError.self) { try Backup.read(Data(#"{"name":"something else"}"#.utf8)) }
    #expect(throws: (any Error).self) { try Backup.read(Data("not json".utf8)) }
}

@Test func backupFileName() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Sarajevo")!
    let date = cal.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 9))!
    #expect(Backup.fileName(on: date, calendar: cal) == "DionOS-backup-2026-11-27")
}

@Test func currentFileIsCopiedBeforeImport() throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: "dionos-b-\(UUID())")
    defer { try? FileManager.default.removeItem(at: dir) }
    let storage = Storage(fileURL: dir.appending(path: "dionos.json"))
    #expect(try storage.backUpCurrentFile(suffix: "before-import") == nil) // nothing to copy yet
    var data = AppData()
    data.habits = [Habit(name: "Gym")]
    try storage.save(data)
    let copy = try #require(try storage.backUpCurrentFile(suffix: "before-import"))
    #expect(copy.lastPathComponent == "dionos-before-import.json")
    #expect(try Storage(fileURL: copy).load().habits.map(\.name) == ["Gym"])
}
