#if canImport(SwiftUI)
import SwiftUI
import DionCore
import DionTheme

/// Uni: overall grades, the current semester, past semesters and backup.
/// Tapping a semester opens its subjects.
struct UniView: View {
    @Environment(AppStore.self) private var store
    @State private var path = NavigationPath()
    @State private var showingAddSubject = false
    @State private var showingSetup = false
    @State private var confirmingFinish = false
    @State private var showingPastSemester = false

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if !store.data.subjects.isEmpty {
                    GradeOverviewSection(summary: store.data.gradeSummary, title: "All semesters")
                }

                if let prompt = store.data.setupPrompt(), prompt != .resume {
                    Section {
                        SetupPromptRow(prompt: prompt, data: store.data) {
                            if prompt == .finish { confirmingFinish = true } else { showingSetup = true }
                        }
                    }
                }

                if let current = store.data.currentSemester {
                    Section {
                        if current.number == nil { SemesterNumberRow(semester: current) }
                        NavigationLink(value: SemesterRoute(id: current.id)) { SemesterRow(semester: current) }
                    } header: {
                        SectionTitle("Current semester", symbol: "graduationcap.fill", color: Theme.indigo)
                    }
                }

                Section {
                    ForEach(store.data.semestersNewestFirst.filter(\.isFinished)) { semester in
                        NavigationLink(value: SemesterRoute(id: semester.id)) { SemesterRow(semester: semester) }
                    }
                    Button("Add past semester", systemImage: "plus") { showingPastSemester = true }
                } header: {
                    SectionTitle("Past semesters", symbol: "clock.arrow.circlepath", color: .purple)
                } footer: {
                    Text("Finished semesters keep their subjects, grades, notes and attendance. Add earlier ones so the overall average includes them.")
                }

                BackupSection()
            }
            .washBackground(Theme.uniWash)
            .navigationTitle("Uni")
            .navigationDestination(for: SemesterRoute.self) { SemesterDetailView(route: $0) }
            .navigationDestination(for: UUID.self) { SubjectDetailView(subjectID: $0) }
            .navigationDestination(for: PartRoute.self) { PartDetailView(route: $0) }
            .navigationDestination(for: NoteRoute.self) { NoteEditorView(noteID: $0.id) }
            .navigationDestination(for: AttendanceRoute.self) { AttendanceHistoryView(route: $0) }
            .toolbar {
                if store.data.currentSemester != nil {
                    Button {
                        showingAddSubject = true
                    } label: {
                        Label("New subject", systemImage: "plus")
                    }
                }
            }
            .finishSemesterDialog(isPresented: $confirmingFinish)
            .sheet(isPresented: $showingAddSubject) {
                SetupFlowView(mode: .newSubject)
            }
            .sheet(isPresented: $showingPastSemester) {
                PastSemesterSheet { id in path.append(SemesterRoute(id: id)) }
            }
            .fullScreenCover(isPresented: $showingSetup) {
                SetupFlowView(mode: .semester)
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
                            NoteRow(note: note, color: subjectColor(store.colorIndex(for: subjectID)))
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
            .washBackground(Theme.subjectWash(subjectColor(store.colorIndex(for: subjectID))))
            .navigationTitle(subject.name)
            // Buttons and links on a subject's page use its color.
            .tint(subjectColor(store.colorIndex(for: subjectID)))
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
/// Rounded square with the subject's first letter, filled with its color.
struct SubjectBadge: View {
    let name: String
    let color: Color

    var body: some View {
        let letters = initials(name)
        Text(letters)
            // Smaller type as more letters have to fit in the same square.
            .font(letters.count <= 1 ? .headline : (letters.count == 2 ? .subheadline.bold() : .caption.bold()))
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .padding(.horizontal, 2)
            .foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .background(
                LinearGradient(colors: [color, color.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .accessibilityHidden(true)
    }
}
#endif
