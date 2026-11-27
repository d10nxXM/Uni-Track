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
                                    Text("\(subject.totalEarned.points) / \(subject.totalMax.points) pts · \(subject.pointsNeededToPass.points) to pass")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onDelete { store.deleteSubjects(at: $0) }
                }
            }
            .sheet(isPresented: $showingSemester) {
                SemesterSheet(semester: store.data.semester)
            }
            .navigationTitle("Uni")
            .navigationDestination(for: UUID.self) { SubjectDetailView(subjectID: $0) }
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
    @State private var showingAddScore = false
    @State private var showingAddDeadline = false
    @State private var showingAddSlot = false
    @State private var editingSlot: ClassSlot?

    var body: some View {
        if let subject = store.data.subjects.first(where: { $0.id == subjectID }) {
            List {
                Section {
                    LabeledContent("Points", value: "\(subject.totalEarned.points) / \(subject.totalMax.points)")
                    LabeledContent("Needed to pass", value: subject.pointsNeededToPass.points)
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

                Section("Scores") {
                    ForEach(subject.scores) { score in
                        LabeledContent(score.name, value: "\(score.earned.points) / \(score.max.points)")
                    }
                    .onDelete { store.deleteScores(at: $0, from: subjectID) }
                    Button("Add score") { showingAddScore = true }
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
            .sheet(isPresented: $showingAddScore) {
                AddScoreSheet { store.addScore($0, to: subjectID) }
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

struct AddScoreSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: @MainActor (ScoreItem) -> Void

    @State private var name = ""
    @State private var earned: Double?
    @State private var maxPoints: Double?

    private var isValid: Bool {
        guard let earned, let maxPoints else { return false }
        return !name.trimmingCharacters(in: .whitespaces).isEmpty && maxPoints > 0 && earned >= 0
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                TextField("Points earned", value: $earned, format: .number)
                    .keyboardType(.decimalPad)
                TextField("Max points", value: $maxPoints, format: .number)
                    .keyboardType(.decimalPad)
            }
            .navigationTitle("New score")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let earned, let maxPoints {
                            onSave(ScoreItem(name: name.trimmingCharacters(in: .whitespaces),
                                             earned: earned, max: maxPoints))
                        }
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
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
