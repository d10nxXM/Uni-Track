#if canImport(SwiftUI)
import SwiftUI
import DionCore
import DionTheme

/// Navigation value for a grade part's page.
struct PartRoute: Hashable {
    let subjectID: UUID
    let partID: UUID
}

// MARK: Subject summary

struct SubjectSummarySection: View {
    let subject: Subject

    var body: some View {
        Section {
            LabeledContent("Points", value: "\(subject.totalEarned.points) / \(subject.totalMax.points)")
            if subject.totalLost > 0 {
                LabeledContent("Lost", value: subject.totalLost.points)
            }
            LabeledContent("Still open", value: subject.totalOpen.points)
            statusRow
            if subject.passStatus != .notPossible && !subject.parts.isEmpty {
                LabeledContent("Best possible grade", value: "\(subject.bestGrade)")
            }
            if subject.passStatus == .passed, let next = subject.nextGrade {
                LabeledContent("For a \(next.grade)", value: "\(next.pointsMissing.points) more")
            }
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if subject.parts.isEmpty {
                    Text("Add the grade breakdown your professor announced, e.g. Midterm 1 (25), Final (40).")
                } else if subject.totalMax != 100 {
                    Text("The parts add up to \(subject.totalMax.points) points instead of 100.")
                        .foregroundStyle(.orange)
                }
                ForEach(subject.partsMissingMinimum) { part in
                    Text("\(part.name): the minimum of \((part.minPoints ?? 0).points) can't be reached anymore.")
                        .foregroundStyle(.red)
                }
            }
        }
    }

    @ViewBuilder private var statusRow: some View {
        switch subject.passStatus {
        case .passed:
            LabeledContent("Status") {
                Text("Passed · grade \(subject.currentGrade)").foregroundStyle(.green)
            }
        case .possible:
            LabeledContent("Needed to pass", value: subject.pointsNeededToPass.points)
        case .notPossible:
            LabeledContent("Status") {
                Text("Can't pass anymore").foregroundStyle(.red)
            }
        }
    }
}

/// Short status for the subject list.
func subjectStatusText(_ subject: Subject) -> String {
    let ects = subject.ects.map { "\($0.points) ECTS" }
    if let grade = subject.finalGrade, subject.isPassed {
        return (["Final grade \(grade)"] + [ects].compactMap { $0 }).joined(separator: " · ")
    }
    let status: String
    if subject.parts.isEmpty {
        status = "No grade breakdown yet"
    } else {
        let points = "\(subject.totalEarned.points) / \(subject.totalMax.points) pts"
        switch subject.passStatus {
        case .passed: status = "\(points) · passed, grade \(subject.currentGrade)"
        case .possible: status = "\(points) · \(subject.pointsNeededToPass.points) to pass"
        case .notPossible: status = "\(points) · can't pass anymore"
        }
    }
    return ([status] + [ects].compactMap { $0 }).joined(separator: " · ")
}

/// ECTS and the official grade of a subject.
struct FinalGradeSection: View {
    @Binding var subject: Subject

    var body: some View {
        Section {
            LabeledContent("ECTS") {
                TextField("Not set", value: $subject.ects, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
            }
            Picker("Final grade", selection: $subject.finalGrade) {
                Text("Not yet").tag(Int?.none)
                ForEach(6...10, id: \.self) { Text("\($0)").tag(Optional($0)) }
            }
            if let suggested = subject.gradeFromPoints, subject.finalGrade != suggested {
                Button("Use \(suggested) from the points") { subject.finalGrade = suggested }
            }
        } header: {
            Text("ECTS and final grade")
        } footer: {
            Text("Set the final grade once it's in your index. Only final grades count towards the average.")
        }
    }
}

/// Average, ECTS and passed subjects over the whole studies.
struct GradeOverviewSection: View {
    let summary: GradeSummary
    var title = "Overview"

    var body: some View {
        Section {
            // Three colored tiles; they stack at very large text sizes.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { tiles }
                VStack(spacing: 10) { tiles }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        } header: {
            SectionTitle(title, symbol: "chart.bar.fill", color: Theme.indigo)
        } footer: {
            if !summary.passedWithoutECTS.isEmpty {
                Text("No ECTS set for \(summary.passedWithoutECTS.joined(separator: ", ")), so not counted in the average.")
                    .foregroundStyle(.orange)
            } else if summary.average == nil {
                Text("ECTS-weighted average of your final grades. Set ECTS and the final grade on each subject.")
            } else {
                Text("ECTS-weighted average of your final grades.")
            }
        }
    }

    @ViewBuilder private var tiles: some View {
        StatTile(value: summary.average.map(Self.format) ?? "–", label: "Average", color: Theme.indigo)
        StatTile(value: "\(summary.ectsEarned.points)/\(summary.ectsTotal.points)", label: "ECTS", color: Theme.teal)
        StatTile(value: "\(summary.passedCount)/\(summary.subjectCount)", label: "Passed", color: .green)
    }

    static func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(2)).locale(appLocale))
    }
}

/// A number with a label on a soft colored card.
struct StatTile: View {
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.title2.bold())
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text(label)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.1)))
        .accessibilityElement(children: .combine)
    }
}

// MARK: Part row

struct PartRow: View {
    let part: GradePart

    private var subtitle: String {
        var parts: [String] = []
        if let date = part.date { parts.append(date.dayLabel) }
        if let min = part.minPoints { parts.append("min \(min.points)") }
        if part.hasItems { parts.append("\(part.items.count) sub-items") }
        if !part.notes.topics.isEmpty { parts.append("\(part.notes.learnedCount)/\(part.notes.topics.count) topics") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(part.name).foregroundStyle(.primary)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if part.minimumMissed {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
            }
            Text(part.hasPoints ? "\(part.earnedPoints.points) / \(part.maxPoints.points)"
                                : "– / \(part.maxPoints.points)")
                .monospacedDigit()
                .foregroundStyle(part.hasPoints ? Color.primary : Color.secondary)
        }
    }
}

// MARK: Part page

struct PartDetailView: View {
    @Environment(AppStore.self) private var store
    let route: PartRoute
    @State private var editingPart = false
    @State private var addingItem = false
    @State private var editingItem: GradeItem?

    var body: some View {
        @Bindable var store = store
        if let i = store.data.subjects.firstIndex(where: { $0.id == route.subjectID }),
           let j = store.data.subjects[i].parts.firstIndex(where: { $0.id == route.partID }) {
            let part = store.data.subjects[i].parts[j]
            List {
                Section {
                    if part.hasItems {
                        LabeledContent("Points", value: "\(part.earnedPoints.points) / \(part.maxPoints.points)")
                    } else {
                        LabeledContent("Points earned") {
                            TextField("Not graded", value: $store.data.subjects[i].parts[j].earned, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                        }
                        LabeledContent("Max", value: part.maxPoints.points)
                    }
                    if let min = part.minPoints {
                        LabeledContent("Minimum") {
                            Text(min.points)
                                .foregroundStyle(part.minimumMissed ? Color.red
                                                 : part.minimumReached == true ? Color.green : Color.secondary)
                        }
                    }
                    if part.hasPoints {
                        LabeledContent("Still open", value: part.openPoints.points)
                    }
                    if let date = part.date {
                        LabeledContent("Date", value: date.dateLabel)
                    }
                    Button("Edit part") { editingPart = true }
                } footer: {
                    if part.minimumMissed {
                        Text("The minimum can't be reached anymore.").foregroundStyle(.red)
                    }
                }

                Section {
                    ForEach(part.items) { item in
                        Button {
                            editingItem = item
                        } label: {
                            ItemRow(item: item)
                        }
                        .tint(.primary)
                    }
                    .onDelete { offsets in
                        store.deleteItems(offsets.map { part.items[$0].id }, fromPart: part.id, subjectID: route.subjectID)
                    }
                    Button("Add sub-item") { addingItem = true }
                } header: {
                    Text("Sub-items")
                } footer: {
                    Text("For a part made of smaller pieces, like Homework 1–5. Its points are their sum, up to \(part.maxPoints.points).")
                }

                StudyNotesSections(notes: $store.data.subjects[i].parts[j].notes,
                                   prompt: "What it covers, format, rules…")
            }
            .navigationTitle(part.name)
            .sheet(isPresented: $editingPart) {
                PartSheet(existing: part) { store.savePart($0, in: route.subjectID) }
            }
            .sheet(isPresented: $addingItem) {
                ItemSheet(number: part.items.count + 1, partName: part.name) {
                    store.saveItem($0, inPart: part.id, subjectID: route.subjectID)
                }
            }
            .sheet(item: $editingItem) { item in
                ItemSheet(existing: item, partName: part.name) {
                    store.saveItem($0, inPart: part.id, subjectID: route.subjectID)
                }
            }
        } else {
            ContentUnavailableView("Part not found", systemImage: "questionmark")
        }
    }
}

private struct ItemRow: View {
    let item: GradeItem

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                if let date = item.date {
                    Text(date.dayLabel).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(item.earned.map { "\($0.points) / \(item.maxPoints.points)" } ?? "– / \(item.maxPoints.points)")
                .monospacedDigit()
                .foregroundStyle(item.earned == nil ? Color.secondary : Color.primary)
        }
    }
}

// MARK: Part editor

struct PartSheet: View {
    @Environment(\.dismiss) private var dismiss
    let existing: GradePart?
    let onSave: @MainActor (GradePart) -> Void

    @State private var name: String
    @State private var maxPoints: Double?
    @State private var minPoints: Double?
    @State private var hasDate: Bool
    @State private var date: Date

    init(existing: GradePart? = nil, onSave: @escaping @MainActor (GradePart) -> Void) {
        self.existing = existing
        self.onSave = onSave
        _name = State(initialValue: existing?.name ?? "")
        _maxPoints = State(initialValue: existing?.maxPoints)
        _minPoints = State(initialValue: existing?.minPoints)
        _hasDate = State(initialValue: existing?.date != nil)
        _date = State(initialValue: existing?.date ?? Date())
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    private var isValid: Bool {
        guard let maxPoints, maxPoints > 0, !trimmedName.isEmpty else { return false }
        if let minPoints { return minPoints >= 0 && minPoints <= maxPoints }
        return true
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, e.g. Midterm 1", text: $name)
                    LabeledContent("Max points") {
                        TextField("25", value: $maxPoints, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Minimum") {
                        TextField("None", value: $minPoints, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                } footer: {
                    Text("Minimum is optional: the points you need on this part, besides 50 overall.")
                }
                Section {
                    Toggle("Has a date", isOn: $hasDate.animation())
                    if hasDate {
                        DatePicker("Date", selection: $date, displayedComponents: .date)
                    }
                } footer: {
                    Text("With a date, it shows up on Today as a deadline and you get reminded until it's graded.")
                }
            }
            .navigationTitle(existing == nil ? "New part" : "Edit part")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let maxPoints else { return }
                        var part = existing ?? GradePart(name: trimmedName, maxPoints: maxPoints)
                        part.name = trimmedName
                        part.maxPoints = maxPoints
                        part.minPoints = minPoints
                        part.date = hasDate ? date : nil
                        onSave(part)
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
        }
    }
}

// MARK: Sub-item editor

struct ItemSheet: View {
    @Environment(\.dismiss) private var dismiss
    let existing: GradeItem?
    let onSave: @MainActor (GradeItem) -> Void

    @State private var name: String
    @State private var maxPoints: Double?
    @State private var earned: Double?
    @State private var hasDate: Bool
    @State private var date: Date

    /// - Parameters:
    ///   - number: for a new item, used to suggest a name like "Homework 3".
    init(existing: GradeItem? = nil, number: Int = 1, partName: String,
         onSave: @escaping @MainActor (GradeItem) -> Void) {
        self.existing = existing
        self.onSave = onSave
        _name = State(initialValue: existing?.name ?? "\(partName) \(number)")
        _maxPoints = State(initialValue: existing?.maxPoints)
        _earned = State(initialValue: existing?.earned)
        _hasDate = State(initialValue: existing?.date != nil)
        _date = State(initialValue: existing?.date ?? Date())
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    private var isValid: Bool {
        guard let maxPoints, maxPoints > 0, !trimmedName.isEmpty else { return false }
        return (earned ?? 0) >= 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    LabeledContent("Max points") {
                        TextField("2", value: $maxPoints, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Points earned") {
                        TextField("Not graded", value: $earned, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
                Section {
                    Toggle("Has a due date", isOn: $hasDate.animation())
                    if hasDate {
                        DatePicker("Due", selection: $date, displayedComponents: .date)
                    }
                }
            }
            .navigationTitle(existing == nil ? "New sub-item" : "Edit sub-item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let maxPoints else { return }
                        onSave(GradeItem(id: existing?.id ?? UUID(), name: trimmedName, maxPoints: maxPoints,
                                         earned: earned, date: hasDate ? date : nil))
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
        }
    }
}

// MARK: Notes + topic checklist

/// A notes text field and a "topics to learn" checklist, as two list sections.
struct StudyNotesSections: View {
    @Binding var notes: StudyNotes
    let prompt: String
    @State private var newTopic = ""

    var body: some View {
        Section("Notes") {
            TextField(prompt, text: $notes.text, axis: .vertical)
                .lineLimit(3...20)
        }

        Section {
            ForEach($notes.topics) { $topic in
                Button {
                    Motion.toggle(becomingDone: !topic.isDone) { topic.isDone.toggle() }
                } label: {
                    HStack {
                        Image(systemName: topic.isDone ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(topic.isDone ? Color.green : Color.secondary)
                            .checkTransition()
                        Text(topic.title)
                            .strikethrough(topic.isDone)
                            .foregroundStyle(topic.isDone ? .secondary : .primary)
                    }
                }
            }
            .onDelete { notes.topics.remove(atOffsets: $0) }

            HStack {
                TextField("New topic", text: $newTopic)
                    .onSubmit(addTopic)
                Button("Add", action: addTopic)
                    .disabled(newTopic.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        } header: {
            Text(notes.topics.isEmpty ? "Topics to learn"
                                      : "Topics to learn · \(notes.learnedCount)/\(notes.topics.count)")
                .contentTransition(.numericText(value: Double(notes.learnedCount)))
        }
    }

    private func addTopic() {
        let title = newTopic.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        notes.topics.append(Topic(title: title))
        newTopic = ""
    }
}

// MARK: What do I need?

/// Pick a grade and see the points still needed on each open part.
struct GradeTargetSection: View {
    let subject: Subject
    @State private var chosenGrade: Int?

    private var grade: Int { chosenGrade ?? subject.suggestedTargetGrade }

    var body: some View {
        let plan = subject.plan(for: grade)
        Section {
            Picker("Grade", selection: Binding(get: { grade }, set: { chosenGrade = $0 })) {
                ForEach(6...10, id: \.self) { Text("\($0)").tag($0) }
            }
            .pickerStyle(.segmented)

            switch plan.outcome {
            case .reached:
                Label("You already have the points for a \(grade).", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            case .impossible:
                Label(subject.partsMissingMinimum.isEmpty
                      ? "Not reachable anymore: \(plan.pointsNeeded.points) needed, only \(plan.openPoints.points) open."
                      : "Not reachable: a part's minimum can't be met anymore.",
                      systemImage: "xmark.octagon.fill")
                    .foregroundStyle(.red)
            case .possible:
                ForEach(plan.targets) { target in
                    LabeledContent(target.name) {
                        Text(target.isPartlyGraded
                             ? "\(target.needed.points) more of \(target.open.points)"
                             : "\(target.needed.points) / \(target.open.points)")
                            .monospacedDigit()
                            .foregroundStyle(target.needed >= target.open ? Color.orange : Color.primary)
                    }
                }
            }
        } header: {
            Text("What do I need?")
        } footer: {
            if plan.outcome == .possible {
                Text("\(plan.pointsNeeded.points) more points for a \(grade): about \(Int((plan.share * 100).rounded(.up)))% of what's still open, never below a part's minimum.")
            }
        }
    }
}
#endif
