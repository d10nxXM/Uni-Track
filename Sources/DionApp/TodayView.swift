#if canImport(SwiftUI)
import SwiftUI
import DionCore

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @State private var newHabit = ""

    private var upcoming: [Deadline] {
        store.data.deadlines
            .filter { $0.daysLeft() >= 0 }
            .sorted { $0.date < $1.date }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Deadlines") {
                    if upcoming.isEmpty {
                        Text("No upcoming deadlines")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(upcoming) { deadline in
                        let days = deadline.daysLeft()
                        HStack {
                            VStack(alignment: .leading) {
                                Text(deadline.title)
                                Text([store.subjectName(for: deadline.subjectID), deadline.kind.label]
                                    .compactMap { $0 }
                                    .joined(separator: " · "))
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

                Section("Habits") {
                    ForEach(store.data.habits) { habit in
                        Button {
                            store.toggleHabit(habit.id)
                        } label: {
                            HStack {
                                Image(systemName: habit.isDone() ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(habit.isDone() ? Color.green : Color.secondary)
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
            .navigationTitle("Today")
        }
    }

    private func addHabit() {
        store.addHabit(named: newHabit)
        newHabit = ""
    }
}
#endif
