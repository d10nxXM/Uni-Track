#if canImport(SwiftUI)
import SwiftUI
import DionCore
import DionTheme

// MARK: Week strip

/// Mon–Sun of the selected week, with arrows to move a week back or forward.
/// The selection highlight slides between days; a new week pushes in from the side it comes from.
struct WeekStrip: View {
    @Binding var selection: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var highlight
    @State private var movingForward = true
    private let calendar = Calendar.current

    private var days: [Date] { Week.days(containing: selection, calendar: calendar) }

    var body: some View {
        let days = days
        let weekStart = days.first ?? selection
        HStack(spacing: 2) {
            Button { shift(by: -7) } label: {
                Image(systemName: "chevron.left").frame(width: 28, height: 44)
            }
            .accessibilityLabel("Previous week")

            ZStack {
                HStack(spacing: 2) {
                    ForEach(days, id: \.self) { day in
                        dayButton(day, weekStart: weekStart)
                    }
                }
                .id(weekStart)
                .transition(reduceMotion ? .opacity : .push(from: movingForward ? .trailing : .leading))
            }
            .clipped()

            Button { shift(by: 7) } label: {
                Image(systemName: "chevron.right").frame(width: 28, height: 44)
            }
            .accessibilityLabel("Next week")
        }
    }

    private func dayButton(_ day: Date, weekStart: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: selection)
        let isToday = calendar.isDateInToday(day)
        return Button { select(day) } label: {
            VStack(spacing: 2) {
                Text(weekdayName(calendar.component(.weekday, from: day), short: true))
                    .font(.caption2)
                Text("\(calendar.component(.day, from: day))")
                    .font(.callout.weight(isToday ? .bold : .regular))
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(isSelected ? Color.white : (isToday ? Color.accentColor : Color.primary))
            .background {
                if isSelected {
                    // Matched only within the same week, so a week change pushes instead of sliding.
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.accentColor)
                        .matchedGeometryEffect(id: weekStart, in: highlight)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func select(_ day: Date) {
        guard !calendar.isDate(day, inSameDayAs: selection) else { return }
        Haptics.selection()
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : Motion.ui) { selection = day }
    }

    private func shift(by days: Int) {
        guard let day = calendar.date(byAdding: .day, value: days, to: selection) else { return }
        movingForward = days > 0
        Haptics.selection()
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : Motion.ui) { selection = day }
    }
}

// MARK: Class row on the timeline

struct ClassRow: View {
    let session: ClassSession
    let color: Color
    var attendance: Attendance.Status?
    var hasNotes = false

    private var isCancelled: Bool { session.status == .cancelled }

    private var details: String {
        [session.slot.kind.label, session.room].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var changeText: String? {
        switch session.status {
        case .regular:
            return nil
        case .cancelled:
            return "Cancelled"
        case .changed:
            var parts: [String] = []
            if session.day != session.originalDay, let from = DayKey.date(session.originalDay) {
                parts.append("Moved from \(from.dayLabel)")
            }
            if session.start != session.slot.start || session.end != session.slot.end {
                parts.append("Usually \(session.slot.start.text)–\(session.slot.end.text)")
            }
            if session.room != session.slot.room {
                parts.append(session.slot.room.isEmpty ? "Room changed" : "Usually \(session.slot.room)")
            }
            return parts.isEmpty ? "Changed" : parts.joined(separator: " · ")
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(session.start.text).font(.subheadline.monospacedDigit())
                Text(session.end.text).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            .frame(width: 46, alignment: .trailing)

            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(session.subjectName)
                    .strikethrough(isCancelled)
                    .foregroundStyle(.primary)
                if !details.isEmpty {
                    Text(details).font(.caption).foregroundStyle(.secondary)
                }
                if let changeText {
                    Text(changeText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isCancelled ? Color.red : Color.orange)
                }
                if !session.note.isEmpty {
                    Text(session.note).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if hasNotes {
                Image(systemName: "note.text").foregroundStyle(.secondary)
            }
            if let attendance, !isCancelled {
                AttendanceIcon(status: attendance)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .opacity(isCancelled ? 0.6 : 1)
        .contentShape(Rectangle())
    }
}

// MARK: One-off change for a single class

struct ClassChangeSheet: View {
    enum Mode: Hashable { case asUsual, cancelled, changed }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let session: ClassSession

    @State private var mode: Mode
    @State private var date: Date
    @State private var start: Date
    @State private var end: Date
    @State private var room: String
    @State private var note: String
    @State private var notePath: [NoteRoute] = []

    init(session: ClassSession) {
        self.session = session
        let mode: Mode = switch session.status {
        case .regular: .asUsual
        case .cancelled: .cancelled
        case .changed: .changed
        }
        _mode = State(initialValue: mode)
        _date = State(initialValue: DayKey.date(session.day) ?? Date())
        _start = State(initialValue: session.start.asDate)
        _end = State(initialValue: session.end.asDate)
        _room = State(initialValue: session.room)
        _note = State(initialValue: session.note)
    }

    private var usualText: String {
        let day = DayKey.date(session.originalDay)?.dayLabel ?? session.originalDay
        let room = session.slot.room.isEmpty ? "" : ", \(session.slot.room)"
        return "\(day), \(session.slot.start.text)–\(session.slot.end.text)\(room)"
    }

    private var isValid: Bool {
        mode != .changed || TimeOfDay(end) > TimeOfDay(start)
    }

    var body: some View {
        NavigationStack(path: $notePath) {
            Form {
                Section {
                    LabeledContent(session.subjectName, value: session.slot.kind.label)
                    LabeledContent("Usually", value: usualText)
                }

                Section {
                    Picker("This class", selection: $mode) {
                        Text("As usual").tag(Mode.asUsual)
                        Text("Cancelled").tag(Mode.cancelled)
                        Text("Changed").tag(Mode.changed)
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text("Only changes this one class. To change it every week, edit the timetable in Uni.")
                }

                if mode == .changed {
                    Section("New time and place") {
                        DatePicker("Date", selection: $date, displayedComponents: .date)
                        DatePicker("Start", selection: $start, displayedComponents: .hourAndMinute)
                        DatePicker("End", selection: $end, displayedComponents: .hourAndMinute)
                        TextField("Room", text: $room)
                        if !isValid {
                            Text("End must be after start.").foregroundStyle(.red)
                        }
                    }
                }

                if mode != .asUsual {
                    Section {
                        TextField("Note (optional)", text: $note, axis: .vertical)
                    }
                }

                Section("Notes") {
                    let notes = store.data.notes(for: session)
                    ForEach(notes) { note in
                        NavigationLink(value: NoteRoute(id: note.id)) {
                            NoteRow(note: note, color: subjectColor(store.colorIndex(for: session.subjectID)))
                        }
                    }
                    Button(notes.isEmpty ? "Write notes for this class" : "Another note", systemImage: "square.and.pencil") {
                        notePath.append(NoteRoute(id: notes.isEmpty ? store.noteID(for: session)
                                                                    : store.addNote(for: session)))
                    }
                }

                if mode != .cancelled {
                    Section {
                        Picker("Attendance", selection: Binding(
                            get: { store.data.attendanceStatus(of: session) },
                            set: { store.setAttendance($0, for: session) })) {
                            Text("–").tag(Attendance.Status?.none)
                            ForEach(Attendance.Status.allCases, id: \.self) { Text($0.label).tag(Optional($0)) }
                        }
                        .pickerStyle(.segmented)
                    } header: {
                        Text("Attendance")
                    } footer: {
                        Text("Saved right away. Tip: swipe right on a class in Today to mark it quickly.")
                    }
                }
            }
            .navigationDestination(for: NoteRoute.self) { NoteEditorView(noteID: $0.id) }
            .navigationTitle("Change class")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!isValid)
                }
            }
        }
    }

    private func save() {
        let slot = session.slot
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        switch mode {
        case .asUsual:
            store.removeClassChange(slotID: slot.id, day: session.originalDay)
        case .cancelled:
            store.setClassChange(ClassChange(slotID: slot.id, day: session.originalDay, isCancelled: true, note: note))
        case .changed:
            let newDay = DayKey.make(date)
            let newStart = TimeOfDay(start)
            let newEnd = TimeOfDay(end)
            let newRoom = room.trimmingCharacters(in: .whitespaces)
            let change = ClassChange(
                slotID: slot.id,
                day: session.originalDay,
                newDay: newDay == session.originalDay ? nil : newDay,
                newStart: newStart == slot.start ? nil : newStart,
                newEnd: newEnd == slot.end ? nil : newEnd,
                newRoom: newRoom == slot.room ? nil : newRoom,
                note: note
            )
            let changesNothing = change.newDay == nil && change.newStart == nil && change.newEnd == nil
                && change.newRoom == nil && note.isEmpty
            if changesNothing {
                store.removeClassChange(slotID: slot.id, day: session.originalDay)
            } else {
                store.setClassChange(change)
            }
        }
        dismiss()
    }
}

// MARK: Weekly timetable slot editor

struct SlotSheet: View {
    @Environment(\.dismiss) private var dismiss
    let existing: ClassSlot?
    let onSave: @MainActor (ClassSlot) -> Void

    @State private var kind: ClassSlot.Kind
    @State private var weekday: Int
    @State private var start: Date
    @State private var end: Date
    @State private var room: String

    /// `template` fills in a new class from an earlier one (e.g. the last class entered during setup).
    init(existing: ClassSlot? = nil, template: ClassSlot? = nil, onSave: @escaping @MainActor (ClassSlot) -> Void) {
        self.existing = existing
        self.onSave = onSave
        let base = existing ?? template
        _kind = State(initialValue: base?.kind ?? .lecture)
        _weekday = State(initialValue: base?.weekday ?? 2)
        _start = State(initialValue: (base?.start ?? TimeOfDay(hour: 8)).asDate)
        _end = State(initialValue: (base?.end ?? TimeOfDay(hour: 9, minute: 30)).asDate)
        _room = State(initialValue: base?.room ?? "")
    }

    private var isValid: Bool { TimeOfDay(end) > TimeOfDay(start) }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Type", selection: $kind) {
                    ForEach(ClassSlot.Kind.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)

                Picker("Day", selection: $weekday) {
                    ForEach(weekdaysMondayFirst, id: \.self) { Text(weekdayName($0)).tag($0) }
                }
                DatePicker("Start", selection: $start, displayedComponents: .hourAndMinute)
                DatePicker("End", selection: $end, displayedComponents: .hourAndMinute)
                TextField("Room", text: $room)
                if !isValid {
                    Text("End must be after start.").foregroundStyle(.red)
                }
            }
            .navigationTitle(existing == nil ? "New class" : "Edit class")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(ClassSlot(id: existing?.id ?? UUID(), kind: kind, weekday: weekday,
                                         start: TimeOfDay(start), end: TimeOfDay(end),
                                         room: room.trimmingCharacters(in: .whitespaces)))
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
        }
    }
}

// MARK: Semester dates

struct SemesterSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    private let hasSemester: Bool
    @State private var start: Date
    @State private var end: Date

    init(semester: Semester?) {
        hasSemester = semester != nil
        let now = Date()
        _start = State(initialValue: semester?.start ?? now)
        _end = State(initialValue: semester?.end ?? Calendar.current.date(byAdding: .month, value: 4, to: now) ?? now)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Start", selection: $start, displayedComponents: .date)
                    DatePicker("End", selection: $end, in: start..., displayedComponents: .date)
                } footer: {
                    Text("Classes are only shown between these dates, so they don't appear during exam periods or holidays.")
                }
                if hasSemester {
                    Section {
                        Button("Remove dates", role: .destructive) {
                            store.data.semester = nil
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Semester")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.data.semester = Semester(start: start, end: max(start, end))
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: Attendance

extension Attendance.Status {
    var label: String {
        switch self {
        case .present: "Present"
        case .absent: "Absent"
        case .excused: "Excused"
        }
    }

    var symbol: String {
        switch self {
        case .present: "checkmark.circle.fill"
        case .absent: "xmark.circle.fill"
        case .excused: "minus.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .present: .green
        case .absent: .red
        case .excused: .gray
        }
    }
}

struct AttendanceIcon: View {
    let status: Attendance.Status

    var body: some View {
        Image(systemName: status.symbol)
            .foregroundStyle(status.color)
            .checkTransition()
            .accessibilityLabel(status.label)
    }
}
#endif
