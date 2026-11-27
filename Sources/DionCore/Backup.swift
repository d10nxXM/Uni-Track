import Foundation

public enum Backup {
    /// e.g. "DionOS-backup-2026-11-27".
    public static func fileName(on date: Date = Date(), calendar: Calendar = .current) -> String {
        "DionOS-backup-\(DayKey.make(date, calendar: calendar))"
    }

    /// Reads a backup file. Rejects JSON that isn't DionOS data instead of importing an empty app.
    public static func read(_ data: Data) throws -> AppData {
        let object = try JSONSerialization.jsonObject(with: data)
        guard let dict = object as? [String: Any],
              !Set(dict.keys).isDisjoint(with: ["subjects", "notes", "deadlines", "habits", "events",
                                                 "reminders", "todos", "semester", "classChanges", "attendance", "studySessions", "semesters"]) else {
            throw BackupError.notADionOSBackup
        }
        return try Storage.decode(data)
    }

    /// Short description of what's in the data, for the import confirmation.
    public static func summary(of data: AppData) -> String {
        func count(_ n: Int, _ one: String, _ many: String) -> String? {
            n == 0 ? nil : "\(n) \(n == 1 ? one : many)"
        }
        let parts = [
            count(data.subjects.count, "subject", "subjects"),
            count(data.notes.count, "note", "notes"),
            count(data.events.count, "plan", "plans"),
            count(data.reminders.count, "reminder", "reminders"),
            count(data.todos.count, "to-do", "to-dos"),
            count(data.deadlines.count, "deadline", "deadlines"),
            count(data.habits.count, "habit", "habits"),
        ].compactMap { $0 }
        return parts.isEmpty ? "No data" : parts.joined(separator: ", ")
    }
}

public enum BackupError: Error, LocalizedError {
    case notADionOSBackup

    public var errorDescription: String? {
        switch self {
        case .notADionOSBackup: "This file isn't a DionOS backup."
        }
    }
}
