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
            .sorted { $0.createdAt > $1.createdAt }
    }
}
