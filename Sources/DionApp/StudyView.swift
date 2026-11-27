#if canImport(SwiftUI)
import SwiftUI
import DionCore
import DionTheme

/// The Study tab: focus timer, what's coming up, this week's study time and past sessions.
struct StudyView: View {
    @Environment(AppStore.self) private var store
    @AppStorage("focusSubject") private var focusSubjectRaw = ""
    @AppStorage("focusMinutes") private var focusMinutes = 25
    @State private var showingAddSession = false
    @State private var confirmingCancel = false

    private var focusSubjectID: UUID? {
        UUID(uuidString: focusSubjectRaw).flatMap { id in store.data.activeSubjects.contains { $0.id == id } ? id : nil }
    }

    var body: some View {
        NavigationStack {
            List {
                focusSection
                comingUpSection
                weekSection
                sessionsSection
            }
            .washBackground(Theme.studyWash)
            .navigationTitle("Study")
            .toolbar {
                Button { showingAddSession = true } label: {
                    Label("Add session", systemImage: "plus")
                }
            }
            .sheet(isPresented: $showingAddSession) {
                AddSessionSheet(subjectID: focusSubjectID)
            }
        }
    }

    private func color(for subjectID: UUID?) -> Color {
        subjectID.map { subjectColor(store.colorIndex(for: $0)) } ?? Theme.study
    }

    private func name(for subjectID: UUID?) -> String {
        store.subjectName(for: subjectID) ?? "General"
    }

    // MARK: Focus

    @ViewBuilder private var focusSection: some View {
        Section {
            if let focus = store.data.activeFocus {
                RunningFocusView(focus: focus, name: name(for: focus.subjectID), color: color(for: focus.subjectID))
                HStack(spacing: 12) {
                    Button(role: .destructive) { confirmingCancel = true } label: {
                        Text("Cancel").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Button {
                        Motion.commit { _ = store.finishFocus() }
                        Haptics.success()
                    } label: {
                        Text("Finish").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(color(for: focus.subjectID))
                }
                .controlSize(.large)
                .confirmationDialog("Cancel this session?", isPresented: $confirmingCancel, titleVisibility: .visible) {
                    Button("Cancel session", role: .destructive) { withAnimation(Motion.ui) { store.cancelFocus() } }
                    Button("Keep going", role: .cancel) {}
                } message: {
                    Text("The time so far won't be saved. Tap Finish instead to keep it.")
                }
            } else {
                Picker("Subject", selection: $focusSubjectRaw) {
                    Text("General").tag("")
                    ForEach(store.data.activeSubjects) { subject in
                        Text(subject.name).tag(subject.id.uuidString)
                    }
                }
                Picker("Length", selection: $focusMinutes) {
                    Text("25 min").tag(25)
                    Text("50 min").tag(50)
                    Text("90 min").tag(90)
                }
                .pickerStyle(.segmented)
                Button {
                    withAnimation(Motion.ui) { store.startFocus(subjectID: focusSubjectID, minutes: focusMinutes) }
                    Haptics.completed()
                } label: {
                    Label("Start focus", systemImage: "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(color(for: focusSubjectID))
                .listRowSeparator(.hidden)
            }
        } header: {
            SectionTitle("Focus", symbol: "timer", color: Theme.study)
        } footer: {
            if store.data.activeFocus != nil {
                Text("Keeps running when you close the app. You'll get a notification when the time is up; overtime counts too.")
            }
        }
    }

    // MARK: Coming up

    @ViewBuilder private var comingUpSection: some View {
        let exams = store.data.upcomingExams()
        Section {
            if exams.isEmpty {
                Text("Nothing due in the next 6 weeks. Dated grade parts and deadlines show up here.")
                    .foregroundStyle(.secondary)
            }
            ForEach(exams) { exam in
                ExamCardRow(exam: exam, subjectName: store.subjectName(for: exam.due.subjectID),
                            color: color(for: exam.due.subjectID),
                            canStart: store.data.activeFocus == nil) {
                    focusSubjectRaw = exam.due.subjectID?.uuidString ?? ""
                    withAnimation(Motion.ui) { store.startFocus(subjectID: exam.due.subjectID, minutes: focusMinutes) }
                    Haptics.completed()
                }
                .tintedRow(color(for: exam.due.subjectID))
            }
        } header: {
            SectionTitle("Coming up", symbol: "flag.fill", color: .pink)
        }
    }

    // MARK: This week

    @ViewBuilder private var weekSection: some View {
        let week = store.data.studyTime(inWeekOf: Date())
        let total = week.reduce(0) { $0 + $1.minutes }
        let streak = store.data.studyStreak()
        Section {
            HStack(spacing: 10) {
                StatTile(value: durationText(minutes: total), label: "This week", color: Theme.study)
                StatTile(value: "\(streak) \(streak == 1 ? "day" : "days")", label: "Streak 🔥", color: Theme.amber)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            if week.isEmpty {
                Text("No study yet this week. Start a focus session above.")
                    .foregroundStyle(.secondary)
            } else {
                let longest = week.map(\.minutes).max() ?? 1
                ForEach(week) { item in
                    StudyBar(name: name(for: item.subjectID), minutes: item.minutes, longest: longest,
                             color: color(for: item.subjectID))
                }
            }
        } header: {
            SectionTitle("This week", symbol: "chart.bar.fill", color: Theme.indigo)
        }
    }

    // MARK: Sessions

    @ViewBuilder private var sessionsSection: some View {
        let sessions = Array(store.data.studySessions.sorted { $0.start > $1.start }.prefix(15))
        if !sessions.isEmpty {
            Section {
                ForEach(sessions) { session in
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 2).fill(color(for: session.subjectID)).frame(width: 4)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name(for: session.subjectID))
                            Text("\(session.start.dayLabel) · \(TimeOfDay(session.start).text)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(durationText(minutes: session.minutes))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(color(for: session.subjectID))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .onDelete { offsets in
                    withAnimation(Motion.ui) { store.deleteStudySessions(offsets.map { sessions[$0].id }) }
                }
            } header: {
                SectionTitle("Sessions", symbol: "clock.arrow.circlepath", color: Theme.teal)
            }
        }
    }
}

// MARK: Pieces

/// Ring with the time left, updated every second.
private struct RunningFocusView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let focus: FocusTimer
    let name: String
    let color: Color

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let over = focus.isOver(at: now)
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(color.opacity(0.18), lineWidth: 14)
                    Circle()
                        .trim(from: 0, to: focus.progress(at: now))
                        .stroke(color, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .linear(duration: 1), value: focus.progress(at: now))
                    VStack(spacing: 4) {
                        Text(over ? "+" + clock(focus.elapsedSeconds(at: now) - Double(focus.plannedMinutes * 60))
                                  : clock(focus.remainingSeconds(at: now)))
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: !over))
                        Text(over ? "Time's up" : "of \(focus.plannedMinutes) min")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(over ? color : .secondary)
                    }
                }
                .frame(width: 210, height: 210)
                .padding(.top, 8)

                Text(name)
                    .font(.headline)
                    .foregroundStyle(color)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(over ? "\(name), time is up" :
                "\(name), \(Int(focus.remainingSeconds(at: now) / 60)) minutes left")
        }
    }

    private func clock(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded(.down))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%02d:%02d", m, sec)
    }
}

private struct ExamCardRow: View {
    let exam: ExamCard
    let subjectName: String?
    let color: Color
    let canStart: Bool
    let onStudy: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exam.due.title).font(.headline)
                    Text([subjectName, exam.due.label, exam.due.date.dayLabel].compactMap { $0 }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                CountdownChip(days: exam.due.daysLeft())
            }
            if exam.topicsTotal > 0 {
                ProgressView(value: Double(exam.topicsLearned), total: Double(exam.topicsTotal)) {
                    Text("\(exam.topicsLearned)/\(exam.topicsTotal) topics learned")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .tint(color)
            }
            HStack {
                Label(exam.minutesStudied > 0 ? "\(durationText(minutes: exam.minutesStudied)) in 30 days"
                                              : "Not studied yet",
                      systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if canStart {
                    Button("Focus", systemImage: "play.fill", action: onStudy)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(color)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// Subject name with a bar as long as its share of the week's study time.
private struct StudyBar: View {
    let name: String
    let minutes: Int
    let longest: Int
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name).font(.subheadline)
                Spacer()
                Text(durationText(minutes: minutes))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(color)
            }
            GeometryReader { geo in
                Capsule()
                    .fill(color.gradient)
                    .frame(width: max(8, geo.size.width * CGFloat(minutes) / CGFloat(max(longest, 1))))
            }
            .frame(height: 8)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Studying done without the timer.
private struct AddSessionSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var subjectRaw: String
    @State private var start = Date().addingTimeInterval(-3600)
    @State private var minutes: Int? = 60

    init(subjectID: UUID?) {
        _subjectRaw = State(initialValue: subjectID?.uuidString ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Subject", selection: $subjectRaw) {
                    Text("General").tag("")
                    ForEach(store.data.activeSubjects) { Text($0.name).tag($0.id.uuidString) }
                }
                DatePicker("Started", selection: $start)
                LabeledContent("Minutes") {
                    TextField("60", value: $minutes, format: .number)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
            }
            .navigationTitle("Add session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.addStudySession(StudySession(subjectID: UUID(uuidString: subjectRaw),
                                                           start: start, minutes: minutes ?? 0))
                        dismiss()
                    }
                    .disabled((minutes ?? 0) < 1)
                }
            }
        }
    }
}
#endif
