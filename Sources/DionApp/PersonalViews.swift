#if canImport(SwiftUI)
import SwiftUI
import DionCore
import DionTheme

// MARK: Timeline rows

struct EventRow: View {
    let event: Event

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(TimeOfDay(event.start).text).font(.subheadline.monospacedDigit())
                Text(TimeOfDay(event.end).text).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            .frame(width: 46, alignment: .trailing)

            RoundedRectangle(cornerRadius: 2)
                .fill(Theme.plan)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title).foregroundStyle(.primary)
                if !event.note.isEmpty {
                    Text(event.note).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
    }
}

struct ReminderRow: View {
    let reminder: Reminder
    let onToggle: @MainActor () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(TimeOfDay(reminder.date).text)
                .font(.subheadline.monospacedDigit())
                .frame(width: 46, alignment: .trailing)

            Image(systemName: "bell.fill")
                .font(.caption)
                .foregroundStyle(reminder.isDone ? Color.secondary : Theme.reminder)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(reminder.title)
                    .strikethrough(reminder.isDone)
                    .foregroundStyle(reminder.isDone ? .secondary : .primary)
                if !reminder.note.isEmpty {
                    Text(reminder.note).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)

            Button(action: onToggle) {
                Image(systemName: reminder.isDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(reminder.isDone ? Color.green : Color.secondary)
                    .imageScale(.large)
                    .checkTransition()
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(reminder.isDone ? "Mark as not done" : "Mark as done")
        }
        .contentShape(Rectangle())
    }
}

struct TodoRow: View {
    let todo: Todo
    /// Shown when the to-do is from an earlier day and carried over to today.
    let carriedOverFrom: String?
    let onToggle: @MainActor () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack {
                Image(systemName: todo.isDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(todo.isDone ? Color.green : Color.secondary)
                    .checkTransition()
                VStack(alignment: .leading, spacing: 2) {
                    Text(todo.title)
                        .strikethrough(todo.isDone)
                        .foregroundStyle(todo.isDone ? .secondary : .primary)
                    if let carriedOverFrom {
                        Text("From \(carriedOverFrom)").font(.caption).foregroundStyle(.red)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: Plan editor

struct EventSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let existing: Event?

    @State private var title: String
    @State private var day: Date
    @State private var start: Date
    @State private var end: Date
    @State private var note: String

    init(existing: Event? = nil, day: Date) {
        self.existing = existing
        let defaultStart = nextFullHour(on: day)
        _title = State(initialValue: existing?.title ?? "")
        _day = State(initialValue: existing?.start ?? day)
        _start = State(initialValue: existing?.start ?? defaultStart)
        _end = State(initialValue: existing?.end ?? defaultStart.addingTimeInterval(3600))
        _note = State(initialValue: existing?.note ?? "")
    }

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespaces) }
    private var timesValid: Bool { TimeOfDay(end) > TimeOfDay(start) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title)
                Section {
                    DatePicker("Date", selection: $day, displayedComponents: .date)
                    DatePicker("Start", selection: $start, displayedComponents: .hourAndMinute)
                    DatePicker("End", selection: $end, displayedComponents: .hourAndMinute)
                    if !timesValid {
                        Text("End must be after start.").foregroundStyle(.red)
                    }
                }
                Section {
                    TextField("Note (optional)", text: $note, axis: .vertical)
                }
                if let existing {
                    Section {
                        Button("Delete plan", role: .destructive) {
                            store.deleteEvent(existing.id)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? "New plan" : "Edit plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.saveEvent(Event(id: existing?.id ?? UUID(), title: trimmedTitle,
                                              start: TimeOfDay(start).date(on: day),
                                              end: TimeOfDay(end).date(on: day),
                                              note: note.trimmingCharacters(in: .whitespacesAndNewlines)))
                        dismiss()
                    }
                    .disabled(trimmedTitle.isEmpty || !timesValid)
                }
            }
        }
    }
}

// MARK: Reminder editor

struct ReminderSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let existing: Reminder?

    @State private var title: String
    @State private var date: Date
    @State private var note: String
    @State private var isDone: Bool

    init(existing: Reminder? = nil, day: Date) {
        self.existing = existing
        _title = State(initialValue: existing?.title ?? "")
        _date = State(initialValue: existing?.date ?? nextFullHour(on: day))
        _note = State(initialValue: existing?.note ?? "")
        _isDone = State(initialValue: existing?.isDone ?? false)
    }

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title)
                Section {
                    DatePicker("When", selection: $date)
                } footer: {
                    Text("You'll get a notification at this time.")
                }
                Section {
                    TextField("Note (optional)", text: $note, axis: .vertical)
                }
                if let existing {
                    Section {
                        Toggle("Done", isOn: $isDone)
                        Button("Delete reminder", role: .destructive) {
                            store.deleteReminder(existing.id)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? "New reminder" : "Edit reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.saveReminder(Reminder(id: existing?.id ?? UUID(), title: trimmedTitle, date: date,
                                                    isDone: isDone,
                                                    note: note.trimmingCharacters(in: .whitespacesAndNewlines)))
                        dismiss()
                    }
                    .disabled(trimmedTitle.isEmpty)
                }
            }
        }
    }
}

/// The next full hour if `day` is today, otherwise 09:00 on that day.
func nextFullHour(on day: Date) -> Date {
    let calendar = Calendar.current
    let now = Date()
    if calendar.isDate(day, inSameDayAs: now) {
        let hour = min(calendar.component(.hour, from: now) + 1, 23)
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) ?? now
    }
    return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
}
#endif
