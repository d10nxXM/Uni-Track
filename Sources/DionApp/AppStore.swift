#if canImport(SwiftUI)
import Foundation
import Observation
import DionCore

/// Holds all app data and writes it to disk after every change.
@MainActor
@Observable
final class AppStore {
    var data: AppData {
        didSet { save() }
    }
    var lastError: String?

    @ObservationIgnored private let storage: Storage
    /// False if the existing file couldn't be read, so we never overwrite it with empty data.
    @ObservationIgnored private var canSave = true

    init(storage: Storage = Storage(fileURL: URL.documentsDirectory.appending(path: "dionos.json"))) {
        self.storage = storage
        do {
            data = try storage.load()
        } catch {
            data = AppData()
            canSave = false
            lastError = "Couldn't read saved data, so changes won't be saved: \(error.localizedDescription)"
        }
    }

    private func save() {
        guard canSave else { return }
        do {
            try storage.save(data)
        } catch {
            lastError = "Couldn't save: \(error.localizedDescription)"
        }
    }

    // MARK: Subjects

    func subjectName(for id: UUID?) -> String? {
        guard let id else { return nil }
        return data.subjects.first { $0.id == id }?.name
    }

    func addSubject(named name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        data.subjects.append(Subject(name: name))
    }

    func deleteSubjects(at offsets: IndexSet) {
        let ids = Set(offsets.map { data.subjects[$0].id })
        var new = data
        new.subjects.removeAll { ids.contains($0.id) }
        new.deadlines.removeAll { $0.subjectID.map(ids.contains) ?? false }
        data = new
    }

    func addScore(_ score: ScoreItem, to subjectID: UUID) {
        guard let i = data.subjects.firstIndex(where: { $0.id == subjectID }) else { return }
        data.subjects[i].scores.append(score)
    }

    func deleteScores(at offsets: IndexSet, from subjectID: UUID) {
        guard let i = data.subjects.firstIndex(where: { $0.id == subjectID }) else { return }
        let ids = Set(offsets.map { data.subjects[i].scores[$0].id })
        data.subjects[i].scores.removeAll { ids.contains($0.id) }
    }

    // MARK: Deadlines

    func deadlines(for subjectID: UUID) -> [Deadline] {
        data.deadlines.filter { $0.subjectID == subjectID }.sorted { $0.date < $1.date }
    }

    func addDeadline(_ deadline: Deadline) {
        data.deadlines.append(deadline)
    }

    func deleteDeadlines(_ ids: [UUID]) {
        let ids = Set(ids)
        data.deadlines.removeAll { ids.contains($0.id) }
    }

    // MARK: Habits

    func addHabit(named name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        data.habits.append(Habit(name: name))
    }

    func toggleHabit(_ id: UUID) {
        guard let i = data.habits.firstIndex(where: { $0.id == id }) else { return }
        data.habits[i].toggle()
    }

    // MARK: Notes

    func addNote() -> UUID {
        let note = Note(title: "", body: "")
        data.notes.append(note)
        return note.id
    }

    func deleteNotes(_ ids: [UUID]) {
        let ids = Set(ids)
        data.notes.removeAll { ids.contains($0.id) }
    }
}
#endif
