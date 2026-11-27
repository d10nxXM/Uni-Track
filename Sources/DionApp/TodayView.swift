#if canImport(SwiftUI)
import SwiftUI
import DionCore
import DionTheme

struct TodayView: View {
    private enum SheetKind: Identifiable {
        case classChange(ClassSession)
        case newEvent, editEvent(Event)
        case newReminder, editReminder(Reminder)
        case note(UUID)

        var id: String {
            switch self {
            case .classChange(let s): "class-\(s.id)"
            case .newEvent: "new-event"
            case .editEvent(let e): "event-\(e.id)"
            case .newReminder: "new-reminder"
            case .editReminder(let r): "reminder-\(r.id)"
            case .note(let id): "note-\(id)"
            }
        }
    }

    @Environment(AppStore.self) private var store
    @State private var selectedDay = Calendar.current.startOfDay(for: Date())
    @State private var sheet: SheetKind?
    @State private var newTodo = ""
    @State private var newHabit = ""
    @State private var showingWeek = false
    @State private var showingSetup = false
    @AppStorage("scheduleAsGrid") private var scheduleAsGrid = false
    @FocusState private var todoFieldFocused: Bool

    private var isToday: Bool { Calendar.current.isDateInToday(selectedDay) }

    /// Deadlines and dated grade parts. On today: everything still ahead. On another day: what's due that day.
    private var dueItems: [DueItem] {
        if isToday {
            store.data.dueItems.filter { $0.daysLeft() >= 0 }
        } else {
            store.data.dueItems(on: selectedDay)
        }
    }

    private var classCount: Int {
        store.data.classes(on: selectedDay).filter { $0.status != .cancelled }.count
    }

    private var emptyScheduleText: String {
        if store.data.subjects.allSatisfy({ $0.slots.isEmpty }) {
            return "Nothing planned. Tap + for a plan or reminder."
        }
        if let semester = store.data.semester, !semester.contains(selectedDay) {
            return "Nothing planned (outside the semester)"
        }
        return "Nothing planned"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TodayHeader(day: selectedDay, isToday: isToday,
                                classes: classCount, due: dueItems.count,
                                todos: store.data.todos(on: selectedDay).filter { !$0.isDone }.count)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 0, trailing: 4))
                }
                scheduleSection
                todoSection
                deadlineSection
                habitSection
            }
            .scrollContentBackground(.hidden)
            .background { SkyBackground() }
            .safeAreaInset(edge: .top, spacing: 0) {
                WeekStrip(selection: $selectedDay)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial)
            }
            .navigationTitle(isToday ? "Today" : selectedDay.dayLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Week", systemImage: "calendar") { showingWeek = true }
                    if !isToday {
                        Button("Today") { withAnimation(Motion.ui) { selectedDay = Calendar.current.startOfDay(for: Date()) } }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Plan", systemImage: "calendar") { sheet = .newEvent }
                        Button("Reminder", systemImage: "bell") { sheet = .newReminder }
                        Button("To-do", systemImage: "checklist") { todoFieldFocused = true }
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                }
            }
            .fullScreenCover(isPresented: $showingSetup) {
                SetupFlowView(mode: .semester)
            }
            .sheet(isPresented: $showingWeek) {
                WeekView(selectedDay: $selectedDay)
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .classChange(let session): ClassChangeSheet(session: session)
                case .newEvent: EventSheet(day: selectedDay)
                case .editEvent(let event): EventSheet(existing: event, day: selectedDay)
                case .newReminder: ReminderSheet(day: selectedDay)
                case .editReminder(let reminder): ReminderSheet(existing: reminder, day: selectedDay)
                case .note(let id): NoteSheet(noteID: id)
                }
            }
        }
    }

    // MARK: Sections

    private var scheduleSection: some View {
        Section {
            let agenda = store.data.agenda(on: selectedDay)
            if let prompt = store.data.setupPrompt() {
                SetupPromptRow(prompt: prompt, semesterEnd: store.data.semester?.end) { showingSetup = true }
            }
            if agenda.isEmpty {
                Text(emptyScheduleText).foregroundStyle(.secondary)
            } else if scheduleAsGrid {
                DayGridView(timeline: TimelineLayout.make(agenda: agenda, on: selectedDay),
                            isToday: isToday, onTap: open)
                    .listRowInsets(EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8))
            }
            if !scheduleAsGrid {
                scheduleList(agenda)
            }
        } header: {
            HStack {
                SectionTitle("Schedule", symbol: "calendar", color: Theme.indigo)
                Spacer()
                Picker("Style", selection: $scheduleAsGrid.animation(Motion.ui)) {
                    Image(systemName: "list.bullet").tag(false)
                    Image(systemName: "calendar.day.timeline.left").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 96)
            }
        }
    }

    private func open(_ entry: AgendaEntry) {
        switch entry {
        case .classSession(let session): sheet = .classChange(session)
        case .event(let event): sheet = .editEvent(event)
        case .reminder(let reminder): sheet = .editReminder(reminder)
        }
    }

    @ViewBuilder
    private func scheduleList(_ agenda: [AgendaEntry]) -> some View {
        Group {
            ForEach(agenda) { entry in
                switch entry {
                case .classSession(let session):
                    Button {
                        sheet = .classChange(session)
                    } label: {
                        ClassRow(session: session, color: subjectColor(store.colorIndex(for: session.subjectID)),
                                 attendance: store.data.attendanceStatus(of: session),
                                 hasNotes: !store.data.notes(for: session).isEmpty)
                    }
                    .tint(.primary)
                    .tintedRow(session.status == .cancelled ? .gray : subjectColor(store.colorIndex(for: session.subjectID)))
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        if session.status != .cancelled {
                            Button("Present", systemImage: "checkmark") { Motion.commit { store.setAttendance(.present, for: session) } }
                                .tint(.green)
                            Button("Absent", systemImage: "xmark") { Motion.commit { store.setAttendance(.absent, for: session) } }
                                .tint(.red)
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        Button("Notes", systemImage: "note.text") { sheet = .note(store.noteID(for: session)) }
                            .tint(.indigo)
                    }
                case .event(let event):
                    Button {
                        sheet = .editEvent(event)
                    } label: {
                        EventRow(event: event)
                    }
                    .tint(.primary)
                    .tintedRow(Theme.plan)
                case .reminder(let reminder):
                    Button {
                        sheet = .editReminder(reminder)
                    } label: {
                        ReminderRow(reminder: reminder) {
                            Motion.toggle(becomingDone: !reminder.isDone) { store.toggleReminder(reminder.id) }
                        }
                    }
                    .tint(.primary)
                    .tintedRow(reminder.isDone ? .gray : Theme.reminder)
                }
            }
        }
    }

    private var todoSection: some View {
        Section {
            let todos = store.data.todos(on: selectedDay)
            let selectedKey = DayKey.make(selectedDay)
            ForEach(todos) { todo in
                TodoRow(todo: todo,
                        carriedOverFrom: todo.day == selectedKey ? nil : DayKey.date(todo.day)?.dayLabel) {
                    Motion.toggle(becomingDone: !todo.isDone) { store.toggleTodo(todo.id) }
                }
            }
            .onDelete { offsets in store.deleteTodos(offsets.map { todos[$0].id }) }

            HStack {
                TextField("New to-do", text: $newTodo)
                    .focused($todoFieldFocused)
                    .onSubmit(addTodo)
                Button("Add", action: addTodo)
                    .disabled(newTodo.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        } header: {
            SectionTitle("To-do", symbol: "checklist", color: Theme.teal)
        }
    }

    private var deadlineSection: some View {
        Section {
            if dueItems.isEmpty {
                Text(isToday ? "No upcoming deadlines" : "Nothing due")
                    .foregroundStyle(.secondary)
            }
            ForEach(dueItems) { item in
                DueItemRow(item: item, subjectName: store.subjectName(for: item.subjectID),
                           color: item.subjectID.map { subjectColor(store.colorIndex(for: $0)) })
            }
        } header: {
            SectionTitle(isToday ? "Upcoming deadlines" : "Deadlines", symbol: "flag.fill", color: .pink)
        }
    }

    private var habitSection: some View {
        Section {
            ForEach(store.data.habits) { habit in
                let done = habit.isDone(on: selectedDay)
                Button {
                    Motion.toggle(becomingDone: !done) { store.toggleHabit(habit.id, on: selectedDay) }
                } label: {
                    HStack {
                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(done ? Color.green : Color.secondary)
                            .checkTransition()
                        Text(habit.name)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("🔥 \(habit.streak())")
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(habit.streak())))
                            .foregroundStyle(habit.streak() > 0 ? Theme.habit : Color.secondary)
                            .fontWeight(habit.streak() > 0 ? .semibold : .regular)
                    }
                }
            }
            .onDelete { store.data.habits.remove(atOffsets: $0) }

            HStack {
                TextField("New habit", text: $newHabit)
                    .onSubmit(addHabit)
                Button("Add", action: addHabit)
                    .disabled(newHabit.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        } header: {
            SectionTitle("Habits", symbol: "flame.fill", color: Theme.habit)
        }
    }

    // MARK: Actions

    private func addTodo() {
        withAnimation(Motion.ui) { store.addTodo(newTodo, on: selectedDay) }
        newTodo = ""
    }

    private func addHabit() {
        store.addHabit(named: newHabit)
        newHabit = ""
    }
}

private struct DueItemRow: View {
    let item: DueItem
    let subjectName: String?
    var color: Color?

    var body: some View {
        let days = item.daysLeft()
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color ?? Color.secondary)
                .frame(width: 4)
            VStack(alignment: .leading) {
                Text(item.title)
                Text([subjectName, item.label].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            CountdownChip(days: days)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// "3 days" in a capsule colored by urgency.
struct CountdownChip: View {
    let days: Int

    var body: some View {
        let color = Theme.urgency(daysLeft: days)
        Text(daysLeftText(days))
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.15), in: Capsule())
    }
}

/// Section header with a colored symbol, like the lists in Reminders.
struct SectionTitle: View {
    let title: String
    let symbol: String
    let color: Color

    init(_ title: String, symbol: String, color: Color) {
        self.title = title; self.symbol = symbol; self.color = color
    }

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol).foregroundStyle(color)
        }
    }
}

/// Greeting (or the date) and a line of colored counts at the top of Today.
private struct TodayHeader: View {
    let day: Date
    let isToday: Bool
    let classes: Int
    let due: Int
    let todos: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isToday {
                Text(Theme.DayPart(Date()).greeting)
                    .font(.largeTitle.bold())
                Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(appLocale)))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            } else {
                Text(day.formatted(.dateTime.weekday(.wide).locale(appLocale)))
                    .font(.largeTitle.bold())
                Text(day.formatted(.dateTime.day().month(.wide).year().locale(appLocale)))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            // Wraps onto a second line at large text sizes instead of truncating.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { chips }
                VStack(alignment: .leading, spacing: 6) { chips }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var chips: some View {
        if classes + due + todos == 0 {
            chip("Nothing planned", symbol: "sun.max", color: Theme.teal)
        }
        if classes > 0 { chip(classes == 1 ? "1 class" : "\(classes) classes", symbol: "book.fill", color: Theme.indigo) }
        if due > 0 { chip("\(due) due", symbol: "flag.fill", color: .pink) }
        if todos > 0 { chip(todos == 1 ? "1 to-do" : "\(todos) to-dos", symbol: "checklist", color: Theme.teal) }
    }

    private func chip(_ text: String, symbol: String, color: Color) -> some View {
        Label(text, systemImage: symbol)
            .font(.footnote.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(color)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().fill(color.opacity(0.12)))
    }
}

/// A soft sky at the top of Today that follows the time of day and fades into the list background.
private struct SkyBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TimelineView(.everyMinute) { context in
            let part = Theme.DayPart(context.date)
            ZStack(alignment: .top) {
                Color(.systemGroupedBackground)
                LinearGradient(colors: part.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    .opacity(scheme == .dark ? 0.45 : 0.38)
                    .frame(height: 420)
                    .mask(LinearGradient(colors: [.black, .black.opacity(0.6), .clear],
                                         startPoint: .top, endPoint: .bottom))
                    .animation(.easeInOut(duration: 1.5), value: part)
            }
            .ignoresSafeArea()
        }
    }
}
#endif
