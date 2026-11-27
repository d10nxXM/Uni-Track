#if canImport(SwiftUI)
import SwiftUI
import DionCore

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
                scheduleSection
                todoSection
                deadlineSection
                habitSection
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                WeekStrip(selection: $selectedDay)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(.bar)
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
                Text("Schedule")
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
                case .reminder(let reminder):
                    Button {
                        sheet = .editReminder(reminder)
                    } label: {
                        ReminderRow(reminder: reminder) {
                            Motion.toggle(becomingDone: !reminder.isDone) { store.toggleReminder(reminder.id) }
                        }
                    }
                    .tint(.primary)
                }
            }
        }
    }

    private var todoSection: some View {
        Section("To-do") {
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
        }
    }

    private var deadlineSection: some View {
        Section(isToday ? "Upcoming deadlines" : "Deadlines") {
            if dueItems.isEmpty {
                Text(isToday ? "No upcoming deadlines" : "Nothing due")
                    .foregroundStyle(.secondary)
            }
            ForEach(dueItems) { item in
                DueItemRow(item: item, subjectName: store.subjectName(for: item.subjectID))
            }
        }
    }

    private var habitSection: some View {
        Section("Habits") {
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
                            .foregroundStyle(.secondary)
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

    var body: some View {
        let days = item.daysLeft()
        HStack {
            VStack(alignment: .leading) {
                Text(item.title)
                Text([subjectName, item.label].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(daysLeftText(days))
                .monospacedDigit()
                .foregroundStyle(days <= 3 ? Color.red : Color.secondary)
        }
    }
}
#endif
