#if canImport(SwiftUI)
import Foundation
import Observation
import UserNotifications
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
    @ObservationIgnored private let notifications = NotificationScheduler()
    @ObservationIgnored private let widget = WidgetSync()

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
        notifications.reschedule(data)
        widget.update(data)
    }

    // MARK: Study

    func startFocus(subjectID: UUID?, minutes: Int) {
        askForNotificationsIfUndecided() // the end of the session is announced by a notification
        data.activeFocus = FocusTimer(subjectID: subjectID, start: Date(), plannedMinutes: minutes)
    }

    /// Saves the time actually spent (nil if under a minute).
    @discardableResult
    func finishFocus() -> StudySession? {
        data.finishFocus(at: Date())
    }

    func cancelFocus() {
        data.activeFocus = nil
    }

    func addStudySession(_ session: StudySession) {
        data.studySessions.append(session)
    }

    func deleteStudySessions(_ ids: [UUID]) {
        let ids = Set(ids)
        data.studySessions.removeAll { ids.contains($0.id) }
    }

    // MARK: Backup

    /// The current data as a backup file.
    func exportBackup() throws -> Data {
        try Storage.encode(data)
    }

    /// Replaces everything with an imported backup. The old file is kept as dionos-before-import.json.
    func importBackup(_ imported: AppData) {
        do {
            try storage.backUpCurrentFile(suffix: "before-import")
        } catch {
            lastError = "Couldn't keep a copy of the current data, so nothing was imported: \(error.localizedDescription)"
            return
        }
        canSave = true
        data = imported
    }

    // MARK: Notifications

    func requestNotificationPermission() async {
        await notifications.requestPermission()
        notifications.reschedule(data)
    }

    func notificationStatus() async -> UNAuthorizationStatus {
        await notifications.status()
    }

    /// The app never asks on launch. If setup's reminder step was skipped, it asks the first time
    /// something that sends reminders is saved (a reminder, deadline or dated grade part).
    private func askForNotificationsIfUndecided() {
        Task {
            if await notifications.status() == .notDetermined {
                await requestNotificationPermission()
            }
        }
    }

    /// Called when the app comes to the foreground.
    func refreshSystemState() {
        notifications.reschedule(data)
        if canSave { widget.update(data) }
    }

    // MARK: Plans, reminders, to-dos

    func saveEvent(_ event: Event) {
        if let i = data.events.firstIndex(where: { $0.id == event.id }) {
            data.events[i] = event
        } else {
            data.events.append(event)
        }
    }

    func deleteEvent(_ id: UUID) {
        data.events.removeAll { $0.id == id }
    }

    func saveReminder(_ reminder: Reminder) {
        askForNotificationsIfUndecided()
        if let i = data.reminders.firstIndex(where: { $0.id == reminder.id }) {
            data.reminders[i] = reminder
        } else {
            data.reminders.append(reminder)
        }
    }

    func deleteReminder(_ id: UUID) {
        data.reminders.removeAll { $0.id == id }
    }

    func toggleReminder(_ id: UUID) {
        guard let i = data.reminders.firstIndex(where: { $0.id == id }) else { return }
        data.reminders[i].isDone.toggle()
    }

    func addTodo(_ title: String, on day: Date) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        data.todos.append(Todo(title: title, day: DayKey.make(day)))
    }

    func toggleTodo(_ id: UUID) {
        guard let i = data.todos.firstIndex(where: { $0.id == id }) else { return }
        data.todos[i].isDone.toggle()
    }

    func deleteTodos(_ ids: [UUID]) {
        let ids = Set(ids)
        data.todos.removeAll { ids.contains($0.id) }
    }

    // MARK: Subjects

    func subjectName(for id: UUID?) -> String? {
        guard let id else { return nil }
        return data.subjects.first { $0.id == id }?.name
    }

    /// Adds a subject to the given semester, or to the current one.
    @discardableResult
    func addSubject(named name: String, semesterID: UUID? = nil, ects: Double? = nil, finalGrade: Int? = nil) -> UUID? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let subject = Subject(name: name, ects: ects, finalGrade: finalGrade,
                              semesterID: semesterID ?? data.currentSemester?.id)
        data.subjects.append(subject)
        return subject.id
    }

    // MARK: Semesters

    func startOrUpdateCurrentSemester(number: Int?, dates: Semester?) {
        data.startOrUpdateCurrentSemester(number: number, dates: dates)
    }

    func finishCurrentSemester() {
        data.finishCurrentSemester()
    }

    @discardableResult
    func reopenSemester(_ id: UUID) -> Bool {
        data.reopenSemester(id)
    }

    func addPastSemester(number: Int, dates: Semester?) -> UUID {
        data.addPastSemester(number: number, dates: dates).id
    }

    func updateSemester(_ id: UUID, number: Int?, dates: Semester?) {
        guard let i = data.semesters.firstIndex(where: { $0.id == id }) else { return }
        data.semesters[i].number = number
        data.semesters[i].dates = dates
    }

    /// Removes a semester and its subjects (their notes and study time are kept, unlinked).
    func deleteSemester(_ id: UUID) {
        deleteSubjects(ids: data.subjects(in: id).map(\.id))
        data.semesters.removeAll { $0.id == id }
    }

    func deleteSubjects(at offsets: IndexSet) {
        deleteSubjects(ids: offsets.map { data.subjects[$0].id })
    }

    func deleteSubjects(ids: [UUID]) {
        let ids = Set(ids)
        let slotIDs = Set(data.subjects.filter { ids.contains($0.id) }.flatMap { $0.slots.map(\.id) })
        var new = data
        new.subjects.removeAll { ids.contains($0.id) }
        new.deadlines.removeAll { $0.subjectID.map(ids.contains) ?? false }
        new.classChanges.removeAll { slotIDs.contains($0.slotID) }
        new.attendance.removeAll { slotIDs.contains($0.slotID) }
        // Lecture notes are kept, they just lose the link.
        for i in new.notes.indices where new.notes[i].subjectID.map(ids.contains) ?? false {
            new.notes[i].subjectID = nil
        }
        // Study time is kept as general study.
        for i in new.studySessions.indices where new.studySessions[i].subjectID.map(ids.contains) ?? false {
            new.studySessions[i].subjectID = nil
        }
        if let focusSubject = new.activeFocus?.subjectID, ids.contains(focusSubject) {
            new.activeFocus?.subjectID = nil
        }
        data = new
    }

    /// A stable color index for a subject (its position in the list).
    func colorIndex(for subjectID: UUID) -> Int {
        data.subjects.firstIndex { $0.id == subjectID } ?? 0
    }

    // MARK: Timetable

    func saveSlot(_ slot: ClassSlot, in subjectID: UUID) {
        guard let i = data.subjects.firstIndex(where: { $0.id == subjectID }) else { return }
        if let j = data.subjects[i].slots.firstIndex(where: { $0.id == slot.id }) {
            data.subjects[i].slots[j] = slot
        } else {
            data.subjects[i].slots.append(slot)
        }
    }

    func deleteSlots(_ ids: [UUID], from subjectID: UUID) {
        guard let i = data.subjects.firstIndex(where: { $0.id == subjectID }) else { return }
        let ids = Set(ids)
        var new = data
        new.subjects[i].slots.removeAll { ids.contains($0.id) }
        new.classChanges.removeAll { ids.contains($0.slotID) }
        new.attendance.removeAll { ids.contains($0.slotID) }
        data = new
    }

    func setAttendance(_ status: Attendance.Status?, for session: ClassSession) {
        data.setAttendance(status, slotID: session.slot.id, day: session.originalDay)
    }

    func setClassChange(_ change: ClassChange) {
        data.setClassChange(change)
    }

    func removeClassChange(slotID: UUID, day: String) {
        data.removeClassChange(slotID: slotID, day: day)
    }

    // MARK: Grade parts

    func savePart(_ part: GradePart, in subjectID: UUID) {
        if part.date != nil { askForNotificationsIfUndecided() }
        guard let i = data.subjects.firstIndex(where: { $0.id == subjectID }) else { return }
        if let j = data.subjects[i].parts.firstIndex(where: { $0.id == part.id }) {
            data.subjects[i].parts[j] = part
        } else {
            data.subjects[i].parts.append(part)
        }
    }

    func deleteParts(_ ids: [UUID], from subjectID: UUID) {
        guard let i = data.subjects.firstIndex(where: { $0.id == subjectID }) else { return }
        let ids = Set(ids)
        data.subjects[i].parts.removeAll { ids.contains($0.id) }
    }

    func saveItem(_ item: GradeItem, inPart partID: UUID, subjectID: UUID) {
        if item.date != nil { askForNotificationsIfUndecided() }
        guard let i = data.subjects.firstIndex(where: { $0.id == subjectID }),
              let j = data.subjects[i].parts.firstIndex(where: { $0.id == partID }) else { return }
        var part = data.subjects[i].parts[j]
        if let k = part.items.firstIndex(where: { $0.id == item.id }) {
            part.items[k] = item
        } else {
            // Once a part has sub-items, its points come from them.
            if part.items.isEmpty { part.earned = nil }
            part.items.append(item)
        }
        data.subjects[i].parts[j] = part
    }

    func deleteItems(_ ids: [UUID], fromPart partID: UUID, subjectID: UUID) {
        guard let i = data.subjects.firstIndex(where: { $0.id == subjectID }),
              let j = data.subjects[i].parts.firstIndex(where: { $0.id == partID }) else { return }
        let ids = Set(ids)
        data.subjects[i].parts[j].items.removeAll { ids.contains($0.id) }
    }

    // MARK: Deadlines

    func deadlines(for subjectID: UUID) -> [Deadline] {
        data.deadlines.filter { $0.subjectID == subjectID }.sorted { $0.date < $1.date }
    }

    func addDeadline(_ deadline: Deadline) {
        askForNotificationsIfUndecided()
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

    func toggleHabit(_ id: UUID, on day: Date = Date()) {
        guard let i = data.habits.firstIndex(where: { $0.id == id }) else { return }
        data.habits[i].toggle(on: day)
    }

    // MARK: Notes

    func addNote(subjectID: UUID? = nil) -> UUID {
        let note = Note(title: "", body: "", subjectID: subjectID)
        data.notes.append(note)
        return note.id
    }

    func deleteNotes(_ ids: [UUID]) {
        let ids = Set(ids)
        data.notes.removeAll { ids.contains($0.id) }
    }

    /// The note for a class session: the existing one, or a new one titled with the class and date.
    func noteID(for session: ClassSession) -> UUID {
        if let existing = data.notes(for: session).first { return existing.id }
        let note = data.newNote(for: session)
        data.notes.append(note)
        return note.id
    }

    /// A further note for the same class (when one already exists).
    func addNote(for session: ClassSession) -> UUID {
        let note = data.newNote(for: session)
        data.notes.append(note)
        return note.id
    }

    /// Ticks a `- [ ]` item from the rendered note.
    func toggleTask(inNote id: UUID, line: Int) {
        guard let i = data.notes.firstIndex(where: { $0.id == id }) else { return }
        data.notes[i].body = Markdown.toggleTask(in: data.notes[i].body, line: line)
    }
}
#endif
