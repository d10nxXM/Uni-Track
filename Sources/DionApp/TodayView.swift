#if canImport(SwiftUI)
import SwiftUI
import DionCore

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @State private var selectedDay = Calendar.current.startOfDay(for: Date())
    @State private var editingClass: ClassSession?
    @State private var newHabit = ""

    private var isToday: Bool { Calendar.current.isDateInToday(selectedDay) }

    /// On today: everything still ahead. On another day: what's due that day.
    private var deadlines: [Deadline] {
        if isToday {
            store.data.deadlines.filter { $0.daysLeft() >= 0 }.sorted { $0.date < $1.date }
        } else {
            store.data.deadlines(on: selectedDay)
        }
    }

    private var noClassesText: String {
        if let semester = store.data.semester, !semester.contains(selectedDay) {
            return "Outside the semester"
        }
        if store.data.subjects.allSatisfy({ $0.slots.isEmpty }) {
            return "No timetable yet. Add classes in Uni → a subject → Timetable."
        }
        return "No classes"
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Classes") {
                    let classes = store.data.classes(on: selectedDay)
                    if classes.isEmpty {
                        Text(noClassesText).foregroundStyle(.secondary)
                    }
                    ForEach(classes) { session in
                        Button {
                            editingClass = session
                        } label: {
                            ClassRow(session: session, color: subjectColor(store.colorIndex(for: session.subjectID)))
                        }
                        .tint(.primary)
                    }
                }

                Section(isToday ? "Upcoming deadlines" : "Deadlines") {
                    if deadlines.isEmpty {
                        Text(isToday ? "No upcoming deadlines" : "Nothing due")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(deadlines) { deadline in
                        DeadlineRow(deadline: deadline, subjectName: store.subjectName(for: deadline.subjectID))
                    }
                }

                Section("Habits") {
                    ForEach(store.data.habits) { habit in
                        let done = habit.isDone(on: selectedDay)
                        Button {
                            store.toggleHabit(habit.id, on: selectedDay)
                        } label: {
                            HStack {
                                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(done ? Color.green : Color.secondary)
                                Text(habit.name)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text("🔥 \(habit.streak())")
                                    .monospacedDigit()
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
            .safeAreaInset(edge: .top, spacing: 0) {
                WeekStrip(selection: $selectedDay)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(.bar)
            }
            .navigationTitle(isToday ? "Today" : selectedDay.dayLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !isToday {
                    Button("Today") { selectedDay = Calendar.current.startOfDay(for: Date()) }
                }
            }
            .sheet(item: $editingClass) { session in
                ClassChangeSheet(session: session)
            }
        }
    }

    private func addHabit() {
        store.addHabit(named: newHabit)
        newHabit = ""
    }
}

private struct DeadlineRow: View {
    let deadline: Deadline
    let subjectName: String?

    var body: some View {
        let days = deadline.daysLeft()
        HStack {
            VStack(alignment: .leading) {
                Text(deadline.title)
                Text([subjectName, deadline.kind.label].compactMap { $0 }.joined(separator: " · "))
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
