import Foundation

/// Which notes the Notes tab shows.
public enum NoteFilter: Hashable, Sendable {
    case all
    /// Notes without a subject.
    case unfiled
    case subject(UUID)
}

extension AppData {
    /// Notes matching the filter and search text, newest first.
    /// The search looks at the title, body, tags and the linked subject's name.
    public func notes(matching query: String = "", filter: NoteFilter = .all) -> [Note] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return notes
            .filter { note in
                switch filter {
                case .all: true
                case .unfiled: note.subjectID == nil
                case .subject(let id): note.subjectID == id
                }
            }
            .filter { note in
                guard !q.isEmpty else { return true }
                let subjectName = note.subjectID.flatMap { id in subjects.first { $0.id == id }?.name } ?? ""
                return note.title.localizedCaseInsensitiveContains(q)
                    || note.body.localizedCaseInsensitiveContains(q)
                    || note.tags.contains { $0.localizedCaseInsensitiveContains(q) }
                    || subjectName.localizedCaseInsensitiveContains(q)
            }
            .sorted { $0.sortDate > $1.sortDate }
    }

    /// Notes written for one class session.
    public func notes(for session: ClassSession) -> [Note] {
        notes.filter { $0.slotID == session.slot.id && $0.classDay == session.originalDay }
            .sorted { $0.createdAt < $1.createdAt }
    }

    /// A new note for a class session, titled e.g. "Networks – Lecture, 30 Nov".
    public func newNote(for session: ClassSession, calendar: Calendar = .current) -> Note {
        Note(title: Note.classTitle(subject: session.subjectName, kind: session.slot.kind,
                                    day: session.day, calendar: calendar),
             body: "", subjectID: session.subjectID, slotID: session.slot.id, classDay: session.originalDay)
    }
}

extension Note {
    /// Class notes sort by the class's day, other notes by when they were written.
    public var sortDate: Date {
        classDay.flatMap { DayKey.date($0) } ?? createdAt
    }

    /// Whether the note is tied to a class session.
    public var isClassNote: Bool { slotID != nil && classDay != nil }

    static func classTitle(subject: String, kind: ClassSlot.Kind, day: String, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "d MMM"
        let date = DayKey.date(day, calendar: calendar).map(formatter.string(from:)) ?? day
        return "\(subject) – \(kind.label), \(date)"
    }
}
