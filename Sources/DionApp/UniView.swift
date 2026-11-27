#if canImport(SwiftUI)
import SwiftUI
import DionCore

struct UniView: View {
    @Environment(AppStore.self) private var store
    @State private var showingAddSubject = false
    @State private var showingSemester = false
    @State private var newSubjectName = ""

    private var semesterText: String {
        guard let semester = store.data.semester else { return "Not set" }
        return "\(semester.start.dateLabel) – \(semester.end.dateLabel)"
    }

    var body: some View {
        NavigationStack {
            List {
                if !store.data.subjects.isEmpty {
                    GradeOverviewSection(summary: store.data.gradeSummary)
                }

                Section("Semester") {
                    Button {
                        showingSemester = true
                    } label: {
                        LabeledContent("Dates", value: semesterText)
                    }
                    .tint(.primary)
                }

                Section("Subjects") {
                    if store.data.subjects.isEmpty {
                        Text("No subjects yet. Tap + to add one.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(store.data.subjects) { subject in
                        NavigationLink(value: subject.id) {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(subjectColor(store.colorIndex(for: subject.id)))
                                    .frame(width: 10, height: 10)
                                VStack(alignment: .leading) {
                                    Text(subject.name)
                                    Text(subjectStatusText(subject))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onDelete { store.deleteSubjects(at: $0) }
                }

                BackupSection()
            }
            .sheet(isPresented: $showingSemester) {
                SemesterSheet(semester: store.data.semester)
            }
            .navigationTitle("Uni")
            .navigationDestination(for: UUID.self) { SubjectDetailView(subjectID: $0) }
            .navigationDestination(for: PartRoute.self) { PartDetailView(route: $0) }
            .navigationDestination(for: NoteRoute.self) { NoteEditorView(noteID: $0.id) }
            .navigationDestination(for: AttendanceRoute.self) { AttendanceHistoryView(route: $0) }
            .toolbar {
                Button {
                    showingAddSubject = true
                } label: {
                    Image(systemName: "plus")
                }
            }
            .alert("New subject", isPresented: $showingAddSubject) {
                TextField("Name", text: $newSubjectName)
                Button("Cancel", role: .cancel) { newSubjectName = "" }
                Button("Add") {
                    store.addSubject(named: newSubjectName)
                    newSubjectName = ""
                }
            }
        }
    }
}

struct SubjectDetailView: View {
    @Environment(AppStore.self) private var store
    let subjectID: UUID
    @State private var showingAddPart = false
    @State private var showingAddDeadline = false
    @State private var showingAddSlot = false
    @State private var editingSlot: ClassSlot?
    @State private var newNote: NoteRoute?

    var body: some View {
        @Bindable var store = store
        if let i = store.data.subjects.firstIndex(where: { $0.id == subjectID }) {
            let subject = store.data.subjects[i]
            List {
                SubjectSummarySection(subject: subject)

                if !subject.parts.isEmpty && subject.totalOpen > 0 && !subject.isPassed {
                    GradeTargetSection(subject: subject)
                }

                FinalGradeSection(subject: $store.data.subjects[i])

                Section {
                    ForEach(subject.parts) { part in
                        NavigationLink(value: PartRoute(subjectID: subjectID, partID: part.id)) {
                            PartRow(part: part)
                        }
                    }
                    .onDelete { offsets in store.deleteParts(offsets.map { subject.parts[$0].id }, from: subjectID) }
                    Button("Add part") { showingAddPart = true }
                } header: {
                    Text("Grade breakdown")
                } footer: {
                    Text("Enter how the grade is split at the start of the semester. Tap a part to add the points when you get them.")
                }

                StudyNotesSections(notes: $store.data.subjects[i].notes,
                                   prompt: "Syllabus, literature, how the exam works…")

                Section {
                    let notes = store.data.notes(filter: .subject(subjectID))
                    ForEach(notes) { note in
                        NavigationLink(value: NoteRoute(id: note.id)) {
                            NoteRow(note: note)
                        }
                    }
                    .onDelete { offsets in store.deleteNotes(offsets.map { notes[$0].id }) }
                    Button("New note") { newNote = NoteRoute(id: store.addNote(subjectID: subjectID)) }
                } header: {
                    Text("Lecture notes")
                } footer: {
                    Text("Also shown in the Notes tab.")
                }

                Section("Timetable") {
                    let slots = subject.slots.sorted {
                        (weekdayOrder($0.weekday), $0.start) < (weekdayOrder($1.weekday), $1.start)
                    }
                    ForEach(slots) { slot in
                        Button {
                            editingSlot = slot
                        } label: {
                            LabeledContent {
                                Text(slot.room)
                            } label: {
                                Text("\(weekdayName(slot.weekday, short: true)) \(slot.start.text)–\(slot.end.text)")
                                Text(slot.kind.label)
                            }
                        }
                        .tint(.primary)
                    }
                    .onDelete { offsets in store.deleteSlots(offsets.map { slots[$0].id }, from: subjectID) }
                    Button("Add class") { showingAddSlot = true }
                }

                if !subject.slots.isEmpty {
                    AttendanceSection(subject: $store.data.subjects[i])
                }

                Section("Deadlines") {
                    let deadlines = store.deadlines(for: subjectID)
                    ForEach(deadlines) { deadline in
                        LabeledContent {
                            Text(deadline.date.dateLabel)
                        } label: {
                            Text(deadline.title)
                            Text(deadline.kind.label)
                        }
                    }
                    .onDelete { offsets in store.deleteDeadlines(offsets.map { deadlines[$0].id }) }
                    Button("Add deadline") { showingAddDeadline = true }
                }
            }
            .navigationTitle(subject.name)
            .navigationDestination(item: $newNote) { NoteEditorView(noteID: $0.id) }
            .sheet(isPresented: $showingAddPart) {
                PartSheet { store.savePart($0, in: subjectID) }
            }
            .sheet(isPresented: $showingAddDeadline) {
                AddDeadlineSheet(subjectID: subjectID) { store.addDeadline($0) }
            }
            .sheet(isPresented: $showingAddSlot) {
                SlotSheet { store.saveSlot($0, in: subjectID) }
            }
            .sheet(item: $editingSlot) { slot in
                SlotSheet(existing: slot) { store.saveSlot($0, in: subjectID) }
            }
        } else {
            ContentUnavailableView("Subject not found", systemImage: "questionmark")
        }
    }
}

struct AddDeadlineSheet: View {
    @Environment(\.dismiss) private var dismiss
    let subjectID: UUID
    let onSave: @MainActor (Deadline) -> Void

    @State private var title = ""
    @State private var date = Date()
    @State private var kind: Deadline.Kind = .colloquium

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title)
                DatePicker("Date", selection: $date, displayedComponents: .date)
                Picker("Type", selection: $kind) {
                    ForEach(Deadline.Kind.allCases, id: \.self) { Text($0.label).tag($0) }
                }
            }
            .navigationTitle("New deadline")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(Deadline(subjectID: subjectID,
                                        title: title.trimmingCharacters(in: .whitespaces),
                                        date: date, kind: kind))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
#endif
