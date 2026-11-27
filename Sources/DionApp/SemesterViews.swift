#if canImport(SwiftUI)
import SwiftUI
import DionCore
import DionTheme

/// Navigation value for a semester's page.
struct SemesterRoute: Hashable {
    let id: UUID
}

// MARK: Rows

/// "5th semester · Winter 2026/27" with subjects, average and ECTS.
struct SemesterRow: View {
    @Environment(AppStore.self) private var store
    let semester: SemesterInfo

    var body: some View {
        let subjects = store.data.subjects(in: semester.id)
        let summary = store.data.gradeSummary(semester: semester.id)
        HStack(spacing: 12) {
            Text(semester.number.map(String.init) ?? "?")
                .font(.title3.bold())
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(LinearGradient(colors: Theme.uniWash, startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .opacity(semester.isFinished ? 0.75 : 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(semester.title).font(.headline)
                    if !semester.isFinished {
                        Text("CURRENT")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .foregroundStyle(Theme.indigo)
                            .background(Theme.indigo.opacity(0.15), in: Capsule())
                    }
                }
                Text(details(subjects: subjects.count, summary: summary))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func details(subjects: Int, summary: GradeSummary) -> String {
        var parts = [semester.season(), "\(subjects) \(subjects == 1 ? "subject" : "subjects")"].compactMap { $0 }
        if let average = summary.average { parts.append("avg \(GradeOverviewSection.format(average))") }
        if summary.ectsEarned > 0 { parts.append("\(summary.ectsEarned.points) ECTS") }
        return parts.joined(separator: " · ")
    }
}

/// A subject in a semester's list: initials badge, name and status.
struct SubjectListRow: View {
    @Environment(AppStore.self) private var store
    let subject: Subject

    var body: some View {
        NavigationLink(value: subject.id) {
            HStack(spacing: 12) {
                SubjectBadge(name: subject.name, color: subjectColor(store.colorIndex(for: subject.id)))
                VStack(alignment: .leading) {
                    Text(subject.name)
                    Text(subjectStatusText(subject))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .tintedRow(subjectColor(store.colorIndex(for: subject.id)))
    }
}

/// Shown until a migrated semester has its number.
struct SemesterNumberRow: View {
    @Environment(AppStore.self) private var store
    let semester: SemesterInfo

    var body: some View {
        Picker(selection: Binding(
            get: { semester.number ?? 0 },
            set: { store.updateSemester(semester.id, number: $0 == 0 ? nil : $0, dates: semester.dates) })) {
            Text("Choose").tag(0)
            ForEach(1...12, id: \.self) { Text("\(ordinal($0)) semester").tag($0) }
        } label: {
            Label("Which semester of your studies is this?", systemImage: "questionmark.circle.fill")
        }
        .pickerStyle(.menu)
        .tintedRow(Theme.amber)
    }
}

// MARK: Semester page

struct SemesterDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let route: SemesterRoute

    @State private var editing = false
    @State private var showingAddSubject = false
    @State private var showingSetup = false
    @State private var confirmingFinish = false
    @State private var confirmingDelete = false

    var body: some View {
        if let semester = store.data.semesters.first(where: { $0.id == route.id }) {
            let subjects = store.data.subjects(in: semester.id)
            List {
                if semester.number == nil {
                    Section { SemesterNumberRow(semester: semester) }
                }

                if !subjects.isEmpty {
                    GradeOverviewSection(summary: store.data.gradeSummary(semester: semester.id), title: "This semester")
                }

                Section {
                    Button { editing = true } label: {
                        LabeledContent("Dates", value: semester.dates.map { "\($0.start.dateLabel) – \($0.end.dateLabel)" } ?? "Not set")
                    }
                    .tint(.primary)
                } header: {
                    SectionTitle(semester.season() ?? "Dates", symbol: "calendar", color: Theme.teal)
                }

                Section {
                    if !semester.isFinished, store.data.setupPrompt() == .resume {
                        SetupPromptRow(prompt: .resume, data: store.data) { showingSetup = true }
                    }
                    if subjects.isEmpty {
                        Text("No subjects yet.").foregroundStyle(.secondary)
                    }
                    ForEach(subjects) { SubjectListRow(subject: $0) }
                        .onDelete { offsets in store.deleteSubjects(ids: offsets.map { subjects[$0].id }) }
                    Button("Add subject", systemImage: "plus") { showingAddSubject = true }
                } header: {
                    SectionTitle("Subjects", symbol: "books.vertical.fill", color: .purple)
                } footer: {
                    if semester.isFinished {
                        Text("For a finished semester, add a subject with its ECTS and final grade.")
                    }
                }

                Section {
                    if semester.isFinished {
                        Button("Reopen semester", systemImage: "arrow.uturn.backward") {
                            Motion.commit { store.reopenSemester(semester.id) }
                        }
                        .disabled(store.data.currentSemester != nil)
                        Button("Delete semester", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                    } else {
                        Button("Finish semester", systemImage: "flag.checkered") { confirmingFinish = true }
                            .fontWeight(.semibold)
                    }
                } footer: {
                    if semester.isFinished {
                        Text(store.data.currentSemester != nil
                             ? "To reopen this semester, finish the current one first."
                             : "Reopening makes it current again, so its classes show on Today.")
                    } else {
                        Text("When the semester is over: its classes and deadlines leave Today and Study. Subjects, grades, notes and attendance stay here.")
                    }
                }
            }
            .washBackground(Theme.uniWash)
            .navigationTitle(semester.title)
            .finishSemesterDialog(isPresented: $confirmingFinish)
            .confirmationDialog("Delete the \(semester.title.lowercased())?", isPresented: $confirmingDelete,
                                titleVisibility: .visible) {
                Button("Delete semester and its subjects", role: .destructive) {
                    store.deleteSemester(semester.id)
                    dismiss()
                }
            } message: {
                Text("Its \(subjects.count) subjects and their grades are removed. Notes and study time are kept.")
            }
            .sheet(isPresented: $editing) { SemesterEditSheet(semester: semester) }
            .sheet(isPresented: $showingAddSubject) {
                if semester.isFinished {
                    PastSubjectSheet(semesterID: semester.id)
                } else {
                    SetupFlowView(mode: .newSubject)
                }
            }
            .fullScreenCover(isPresented: $showingSetup) { SetupFlowView(mode: .semester) }
        } else {
            ContentUnavailableView("Semester not found", systemImage: "questionmark")
        }
    }
}

// MARK: Finish

extension View {
    /// Asks before finishing the current semester; lists subjects that aren't passed (they stay in it).
    func finishSemesterDialog(isPresented: Binding<Bool>) -> some View {
        modifier(FinishSemesterDialog(isPresented: isPresented))
    }
}

private struct FinishSemesterDialog: ViewModifier {
    @Environment(AppStore.self) private var store
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        let current = store.data.currentSemester
        let unpassed = current.map { store.data.subjects(in: $0.id).filter { !$0.isPassed }.map(\.name) } ?? []
        content.confirmationDialog("Finish the \(current?.title.lowercased() ?? "semester")?",
                                   isPresented: $isPresented, titleVisibility: .visible) {
            Button("Finish semester") {
                Motion.commit { store.finishCurrentSemester() }
                Haptics.success()
            }
        } message: {
            Text("Its classes, deadlines and exams leave Today and Study. Subjects, grades, notes and attendance stay in Uni."
                 + (unpassed.isEmpty ? "" : "\n\nNot passed yet: \(unpassed.joined(separator: ", ")). They stay in this semester."))
        }
    }
}

// MARK: Sheets

/// Number and dates of a semester.
struct SemesterEditSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let semester: SemesterInfo
    @State private var number: Int
    @State private var hasDates: Bool
    @State private var start: Date
    @State private var end: Date

    init(semester: SemesterInfo) {
        self.semester = semester
        let fallback = Semester.suggested()
        _number = State(initialValue: semester.number ?? 1)
        _hasDates = State(initialValue: semester.dates != nil)
        _start = State(initialValue: semester.dates?.start ?? fallback.start)
        _end = State(initialValue: semester.dates?.end ?? fallback.end)
    }

    var body: some View {
        NavigationStack {
            Form {
                Stepper("\(ordinal(number)) semester", value: $number, in: 1...20)
                Section {
                    Toggle("Dates", isOn: $hasDates.animation(Motion.ui))
                    if hasDates {
                        DatePicker("First day", selection: $start, displayedComponents: .date)
                        DatePicker("Last day", selection: $end, in: start..., displayedComponents: .date)
                    }
                } footer: {
                    Text("Classes only show between these dates. The season (winter or summer) comes from the first day.")
                }
            }
            .navigationTitle("Semester")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.updateSemester(semester.id, number: number,
                                             dates: hasDates ? Semester(start: start, end: max(start, end)) : nil)
                        dismiss()
                    }
                }
            }
        }
    }
}

/// A semester from before using the app, for its grades and ECTS.
struct PastSemesterSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let onCreated: (UUID) -> Void

    @State private var number = 1
    @State private var hasDates = true
    @State private var start = Date()
    @State private var end = Date()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("\(ordinal(number)) semester", value: $number, in: 1...20)
                } footer: {
                    Text("Add its subjects with ECTS and final grades next. They count towards your overall average.")
                }
                Section {
                    Toggle("Dates", isOn: $hasDates.animation(Motion.ui))
                    if hasDates {
                        DatePicker("First day", selection: $start, displayedComponents: .date)
                        DatePicker("Last day", selection: $end, in: start..., displayedComponents: .date)
                    }
                } footer: {
                    Text("Suggested from your other semesters; only used for the season and the order.")
                }
            }
            .navigationTitle("Past semester")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let id = store.addPastSemester(number: number,
                                                       dates: hasDates ? Semester(start: start, end: max(start, end)) : nil)
                        dismiss()
                        onCreated(id)
                    }
                }
            }
            .onAppear {
                // The semester before the earliest one so far.
                let lowest = store.data.semesters.compactMap(\.number).min()
                number = max(1, (lowest ?? 2) - 1)
                suggestDates()
            }
            .onChange(of: number) { suggestDates() }
        }
    }

    private func suggestDates() {
        if let dates = store.data.suggestedDates(forNumber: number) {
            start = dates.start
            end = dates.end
        } else {
            hasDates = false
        }
    }
}

/// A finished subject in a past semester: name, ECTS and final grade.
struct PastSubjectSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let semesterID: UUID
    @State private var name = ""
    @State private var ects: Double?
    @State private var grade: Int? = nil
    @FocusState private var nameFocused: Bool

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                    .focused($nameFocused)
                    .textInputAutocapitalization(.words)
                LabeledContent("ECTS") {
                    TextField("e.g. 6", value: $ects, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                Picker("Final grade", selection: $grade) {
                    Text("Not passed").tag(Int?.none)
                    ForEach(6...10, id: \.self) { Text("\($0)").tag(Optional($0)) }
                }
            }
            .navigationTitle("Add subject")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        store.addSubject(named: trimmed, semesterID: semesterID, ects: ects, finalGrade: grade)
                        dismiss()
                    }
                    .disabled(trimmed.isEmpty)
                }
            }
            .onAppear { nameFocused = true }
        }
    }
}
#endif
