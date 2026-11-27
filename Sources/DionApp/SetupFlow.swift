#if canImport(SwiftUI)
import SwiftUI
import UserNotifications
import DionCore

/// Guided setup: semester dates → subjects → each subject's timetable → each subject's details
/// → reminders → summary. Everything is saved as you go, so closing it halfway keeps what's entered.
/// The `.newSubject` mode (Uni → +) runs only name → timetable → details for one subject.
struct SetupFlowView: View {
    enum Mode { case semester, newSubject }
    /// Each step carries the subjects it walks through. Navigation destinations can be built from an
    /// older copy of the view's state, so they must not index into separate @State (that crashed when
    /// the list was set and the step pushed in the same update).
    enum Step: Hashable {
        case subjects
        case timetable(queue: [UUID], index: Int)
        case details(queue: [UUID], index: Int)
        case reminders, done
    }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let mode: Mode

    @State private var path: [Step] = []
    /// Subjects created during this run (only these can be removed again in the subjects step).
    @State private var added: [UUID] = []

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                switch mode {
                case .semester:
                    SemesterStep { path.append(.subjects) }
                case .newSubject:
                    SubjectNameStep { id in
                        added = [id]
                        path.append(.timetable(queue: [id], index: 0))
                    }
                }
            }
            .closeButton(dismiss)
            .navigationDestination(for: Step.self) { step in
                Group {
                    switch step {
                    case .subjects:
                        SubjectsStep(added: $added, onNext: startSubjects)
                    case .timetable(let queue, let i):
                        if queue.indices.contains(i) {
                            TimetableStep(subjectID: queue[i], position: i + 1, count: queue.count) {
                                path.append(i + 1 < queue.count ? .timetable(queue: queue, index: i + 1)
                                                                : .details(queue: queue, index: 0))
                            }
                        } else {
                            nothingToSetUp
                        }
                    case .details(let queue, let i):
                        if queue.indices.contains(i) {
                            DetailsStep(subjectID: queue[i], position: i + 1, count: queue.count,
                                        lastTitle: mode == .newSubject ? "Done" : "Next",
                                        onNext: {
                                            if i + 1 < queue.count {
                                                path.append(.details(queue: queue, index: i + 1))
                                            } else {
                                                afterDetails()
                                            }
                                        },
                                        onLater: afterDetails)
                        } else {
                            nothingToSetUp
                        }
                    case .reminders:
                        RemindersStep { path.append(.done) }
                    case .done:
                        DoneStep { dismiss() }
                    }
                }
                .closeButton(dismiss)
            }
        }
        .interactiveDismissDisabled(mode == .semester)
    }

    /// Subjects added now, plus older ones that still have no classes.
    private func startSubjects() {
        let queue = store.data.activeSubjects
            .filter { added.contains($0.id) || $0.slots.isEmpty }
            .map(\.id)
        path.append(queue.isEmpty ? .reminders : .timetable(queue: queue, index: 0))
    }

    private var nothingToSetUp: some View {
        ContentUnavailableView("Nothing to set up", systemImage: "checkmark.circle",
                               description: Text("Close this and continue from Uni."))
    }

    private func afterDetails() {
        switch mode {
        case .semester: path.append(.reminders)
        case .newSubject: dismiss()
        }
    }
}

private extension View {
    /// Everything is already saved, so leaving is never destructive.
    func closeButton(_ dismiss: DismissAction) -> some View {
        toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
        }
    }

    /// The step's main action, pinned to the bottom within thumb reach.
    func primaryAction(_ title: String, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        safeAreaInset(edge: .bottom) {
            Button(action: action) {
                Text(title).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(disabled)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }
}

// MARK: 1. Semester dates

private struct SemesterStep: View {
    @Environment(AppStore.self) private var store
    let onNext: () -> Void
    @State private var number = 1
    @State private var start: Date
    @State private var end: Date
    @State private var prefilled = false

    init(onNext: @escaping () -> Void) {
        self.onNext = onNext
        // Prefilled with likely dates; set once from the store in onAppear when a current semester exists.
        let guess = Semester.suggested()
        _start = State(initialValue: guess.start)
        _end = State(initialValue: guess.end)
    }

    private var isValid: Bool { Calendar.current.startOfDay(for: end) > Calendar.current.startOfDay(for: start) }

    var body: some View {
        Form {
            Section {
                Stepper("\(ordinal(number)) semester", value: $number, in: 1...20)
                DatePicker("First day", selection: $start, displayedComponents: .date)
                DatePicker("Last day", selection: $end, displayedComponents: .date)
                if !isValid {
                    Label("The last day must be after the first.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            } header: {
                StepHeader(title: "Which semester is it?",
                           text: "Classes only show between these dates, and attendance counts from the first day.")
            } footer: {
                Text("You can change this later on the semester's page in Uni.")
            }
        }
        .navigationTitle("Semester")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Skip") {
                    // Still starts the semester, just without dates (or keeps the current one's).
                    store.startOrUpdateCurrentSemester(number: number, dates: store.data.semester)
                    onNext()
                }
            }
        }
        .primaryAction("Next", disabled: !isValid) {
            store.startOrUpdateCurrentSemester(number: number, dates: Semester(start: start, end: end))
            onNext()
        }
        .onAppear {
            guard !prefilled else { return }
            prefilled = true
            if let current = store.data.currentSemester {
                // Continuing setup of the current semester.
                number = current.number ?? store.data.nextSemesterNumber
                if let dates = current.dates { start = dates.start; end = dates.end }
            } else {
                // A new semester: the next number, dates counted on from the previous one.
                number = store.data.nextSemesterNumber
                if let dates = store.data.suggestedDates(forNumber: number) { start = dates.start; end = dates.end }
            }
        }
    }
}

// MARK: 2. Subjects

private struct SubjectsStep: View {
    @Environment(AppStore.self) private var store
    @Binding var added: [UUID]
    let onNext: () -> Void
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        let subjects = store.data.activeSubjects
        Form {
            Section {
                TextField("Subject name, e.g. Computer Networks", text: $name)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(add)
                    .textInputAutocapitalization(.words)
            } header: {
                StepHeader(title: "Which subjects are you taking?",
                           text: "Type a name and press return. Add them all, then tap Next.")
            }

            if !subjects.isEmpty {
                Section("\(subjects.count) \(subjects.count == 1 ? "subject" : "subjects")") {
                    ForEach(subjects) { subject in
                        HStack {
                            Circle()
                                .fill(subjectColor(store.colorIndex(for: subject.id)))
                                .frame(width: 10, height: 10)
                            Text(subject.name)
                            Spacer()
                            if !added.contains(subject.id) {
                                Text("Already added").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .deleteDisabled(!added.contains(subject.id))
                    }
                    .onDelete(perform: delete)
                }
            }
        }
        .navigationTitle("Subjects")
        .navigationBarTitleDisplayMode(.inline)
        .primaryAction("Next", disabled: subjects.isEmpty, action: onNext)
        .onAppear { if subjects.isEmpty { focused = true } }
    }

    private func add() {
        if let id = store.addSubject(named: name) { added.append(id) }
        name = ""
        focused = true // keep the keyboard up for the next one
    }

    private func delete(_ offsets: IndexSet) {
        // Only subjects added in this run can be removed here (older ones are protected by deleteDisabled).
        let subjects = store.data.activeSubjects
        let ids = offsets.map { subjects[$0].id }.filter(added.contains)
        guard !ids.isEmpty else { return }
        store.deleteSubjects(ids: ids)
        added.removeAll(where: ids.contains)
    }
}

// MARK: New subject (Uni → +)

private struct SubjectNameStep: View {
    @Environment(AppStore.self) private var store
    let onNext: (UUID) -> Void
    @State private var name = ""
    @FocusState private var focused: Bool

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Form {
            Section {
                TextField("Name, e.g. Computer Networks", text: $name)
                    .focused($focused)
                    .submitLabel(.next)
                    .onSubmit(next)
                    .textInputAutocapitalization(.words)
            } header: {
                StepHeader(title: "New subject", text: "Next you'll add its classes and grading.")
            }
        }
        .navigationTitle("New subject")
        .navigationBarTitleDisplayMode(.inline)
        .primaryAction("Next", disabled: trimmed.isEmpty, action: next)
        .onAppear { focused = true }
    }

    private func next() {
        guard let id = store.addSubject(named: trimmed) else { return }
        onNext(id)
    }
}

// MARK: 3. Timetable per subject

private struct TimetableStep: View {
    @Environment(AppStore.self) private var store
    let subjectID: UUID
    let position: Int
    let count: Int
    let onNext: () -> Void

    @State private var showingAdd = false
    @State private var editing: ClassSlot?

    /// The class added most recently anywhere, to prefill the next one.
    @State private var lastAdded: ClassSlot?

    var body: some View {
        if let subject = store.data.subjects.first(where: { $0.id == subjectID }) {
            let slots = subject.slots.sorted {
                (weekdayOrder($0.weekday), $0.start) < (weekdayOrder($1.weekday), $1.start)
            }
            Form {
                Section {
                    if slots.isEmpty {
                        Text("No classes yet").foregroundStyle(.secondary)
                    }
                    ForEach(slots) { slot in
                        Button {
                            editing = slot
                        } label: {
                            LabeledContent {
                                Text(slot.room)
                            } label: {
                                Text("\(weekdayName(slot.weekday)) \(slot.start.text)–\(slot.end.text)")
                                Text(slot.kind.label)
                            }
                        }
                        .tint(.primary)
                    }
                    .onDelete { offsets in store.deleteSlots(offsets.map { slots[$0].id }, from: subjectID) }

                    Button("Add class", systemImage: "plus") { showingAdd = true }
                } header: {
                    StepHeader(progress: progress, title: subject.name,
                               text: "Add every weekly class: lectures, practicals and labs.")
                } footer: {
                    Text("Classes repeat every week. One-off changes are made from Today.")
                }
            }
            .navigationTitle("Timetable")
            .navigationBarTitleDisplayMode(.inline)
            .primaryAction(slots.isEmpty ? "Skip for now" : (position < count ? "Next subject" : "Next"), action: onNext)
            .sheet(isPresented: $showingAdd) {
                SlotSheet(template: lastAdded ?? slots.last) { slot in
                    store.saveSlot(slot, in: subjectID)
                    lastAdded = slot
                }
            }
            .sheet(item: $editing) { slot in
                SlotSheet(existing: slot) { store.saveSlot($0, in: subjectID) }
            }
        }
    }

    private var progress: String? { count > 1 ? "Subject \(position) of \(count)" : nil }
}

// MARK: 4. Details per subject

private struct DetailsStep: View {
    @Environment(AppStore.self) private var store
    let subjectID: UUID
    let position: Int
    let count: Int
    /// Main button on the last subject: "Next" in semester setup, "Done" when adding one subject.
    let lastTitle: String
    let onNext: () -> Void
    let onLater: () -> Void

    @State private var showingAddPart = false

    var body: some View {
        @Bindable var store = store
        if let i = store.data.subjects.firstIndex(where: { $0.id == subjectID }) {
            let subject = store.data.subjects[i]
            Form {
                Section {
                    LabeledContent("ECTS") {
                        TextField("e.g. 6", value: $store.data.subjects[i].ects, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Required attendance") {
                        HStack(spacing: 2) {
                            TextField("None", value: $store.data.subjects[i].attendanceMinimum, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                            if subject.attendanceMinimum != nil { Text("%") }
                        }
                    }
                } header: {
                    StepHeader(progress: count > 1 ? "Subject \(position) of \(count)" : nil, title: subject.name,
                               text: "All optional. Professors often announce this in the first lecture.")
                }

                Section {
                    ForEach(subject.parts) { part in
                        LabeledContent(part.name, value: "\(part.maxPoints.points) pts")
                    }
                    .onDelete { offsets in store.deleteParts(offsets.map { subject.parts[$0].id }, from: subjectID) }
                    Button("Add part", systemImage: "plus") { showingAddPart = true }
                } header: {
                    Text("Grade breakdown")
                } footer: {
                    if !subject.parts.isEmpty {
                        Text("\(subject.totalMax.points) / 100 points")
                            .monospacedDigit()
                            .foregroundStyle(subject.totalMax == 100 ? Color.secondary : Color.orange)
                    } else {
                        Text("E.g. Midterm 1 (25), Midterm 2 (25), Homework (10), Final (40).")
                    }
                }
            }
            .navigationTitle("Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fill in later", action: onLater)
                }
            }
            .primaryAction(position < count ? "Next subject" : lastTitle, action: onNext)
            .sheet(isPresented: $showingAddPart) {
                PartSheet { store.savePart($0, in: subjectID) }
            }
        }
    }
}

// MARK: 5. Reminders

private struct RemindersStep: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openURL) private var openURL
    let onNext: () -> Void
    @State private var status: UNAuthorizationStatus?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: status == .denied ? "bell.slash.fill" : "bell.badge.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                    .symbolRenderingMode(.hierarchical)
                    .accessibilityHidden(true)
                    .padding(.top, 32)

                Text(title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)

                VStack(alignment: .leading, spacing: 12) {
                    point("calendar.badge.exclamationmark", "Deadlines and dated grade parts: 1 week, 3 days and 1 day before, and on the morning.")
                    point("bell", "Your own reminders, at the time you set.")
                    point("hand.raised", "Nothing else. No ads, no streak nagging.")
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if status == .denied {
                    Text("Notifications are turned off for DionOS. You can turn them on in Settings.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 24)
        }
        .navigationTitle("Reminders")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 4) {
                switch status {
                case nil:
                    ProgressView().frame(minHeight: 44)
                case .notDetermined:
                    Button {
                        Task {
                            await store.requestNotificationPermission()
                            onNext()
                        }
                    } label: { Text("Turn on reminders").frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                    Button("Not now", action: onNext)
                        .padding(.vertical, 6)
                case .denied:
                    Button {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    } label: { Text("Open Settings").frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered)
                    Button(action: onNext) { Text("Next").frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                default:
                    Button(action: onNext) { Text("Next").frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                }
            }
            .controlSize(.large)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
        .task { status = await store.notificationStatus() }
    }

    private var title: String {
        switch status {
        case .denied: "Reminders are off"
        case .authorized, .provisional, .ephemeral: "Reminders are on"
        default: "Never miss a deadline"
        }
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: symbol).foregroundStyle(.tint)
        }
        .font(.body)
    }
}

// MARK: 6. Done

private struct DoneStep: View {
    @Environment(AppStore.self) private var store
    let onFinish: () -> Void

    var body: some View {
        let week = store.data.weekTemplate
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.green)
                    .accessibilityHidden(true)
                    .padding(.top, 32)

                Text("You're set").font(.title2.bold())

                Text(summary(week))
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                WeekPreview(week: week)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))

                Text("Mark attendance by swiping on a class in Today. Add grade parts and notes on each subject in Uni.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Done")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .primaryAction("Open Today", action: onFinish)
        .onAppear { Haptics.success() }
    }

    private func summary(_ week: WeekTemplateSummary) -> String {
        let h = week.minutes / 60, m = week.minutes % 60
        let hours = m == 0 ? "\(h) h" : "\(h) h \(m) min"
        return "\(week.subjects) \(week.subjects == 1 ? "subject" : "subjects") · "
            + "\(week.classes) \(week.classes == 1 ? "class" : "classes") · \(hours) a week"
    }
}

/// Monday to Sunday with one colored bar per class.
private struct WeekPreview: View {
    @Environment(AppStore.self) private var store
    let week: WeekTemplateSummary

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(weekdaysMondayFirst, id: \.self) { weekday in
                let slots = week.byWeekday[weekday] ?? []
                VStack(spacing: 4) {
                    Text(weekdayName(weekday, short: true))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(slots, id: \.slot.id) { item in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(subjectColor(store.colorIndex(for: item.subjectID)))
                            .frame(height: 10)
                    }
                    if slots.isEmpty {
                        Text("–").font(.caption2).foregroundStyle(.tertiary)
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(weekdayName(weekday)): \(slots.count) \(slots.count == 1 ? "class" : "classes")")
            }
        }
    }
}

// MARK: Shared

private struct StepHeader: View {
    var progress: String?
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let progress {
                Text(progress.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tint)
            }
            Text(title)
                .font(.title2.bold())
                .foregroundStyle(.primary)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .textCase(nil)
        .padding(.bottom, 8)
        .listRowInsets(EdgeInsets(top: 16, leading: 0, bottom: 8, trailing: 0))
    }
}

/// The semester prompt on Today and Uni: set up, continue, finish or start the next semester.
struct SetupPromptRow: View {
    let prompt: SetupPrompt
    let data: AppData
    let action: () -> Void

    private var title: String {
        switch prompt {
        case .start: "Set up your semester"
        case .resume: "Continue setup"
        case .finish: "Finish the \(data.currentSemester?.title.lowercased() ?? "semester")"
        case .next: "Start the \(ordinal(data.nextSemesterNumber)) semester"
        }
    }

    private var subtitle: String {
        switch prompt {
        case .start, .next: "Dates, subjects and timetable in a few steps"
        case .resume: "Add your classes so Today fills in"
        case .finish: "It ended on \(data.semester?.end.dateLabel ?? "an earlier date")"
        }
    }

    private var symbol: String {
        switch prompt {
        case .finish: "flag.checkered"
        case .next: "calendar.badge.plus"
        default: "sparkles"
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(.primary)
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}
#endif
