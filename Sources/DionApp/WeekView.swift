#if canImport(SwiftUI)
import SwiftUI
import DionCore
import DionTheme

/// The whole week at a glance. Tapping a day opens it on the Today tab.
struct WeekView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedDay: Date
    @State private var weekOf: Date

    init(selectedDay: Binding<Date>) {
        _selectedDay = selectedDay
        _weekOf = State(initialValue: selectedDay.wrappedValue)
    }

    private var calendar: Calendar { .current }

    private var rangeText: String {
        let days = Week.days(containing: weekOf)
        guard let first = days.first, let last = days.last else { return "" }
        return "\(first.formatted(.dateTime.day().month(.abbreviated).locale(appLocale))) – "
            + last.formatted(.dateTime.day().month(.abbreviated).year().locale(appLocale))
    }

    var body: some View {
        NavigationStack {
            let week = store.data.weekOverview(containing: weekOf)
            List {
                Section {
                    HStack {
                        stat("\(week.classCount)", "classes")
                        Divider()
                        stat(hoursText(week.classMinutes), "in class")
                        Divider()
                        stat("\(week.dueCount)", week.dueCount == 1 ? "deadline" : "deadlines")
                    }
                    .frame(maxWidth: .infinity)
                }

                ForEach(week) { day in
                    Section {
                        Button {
                            selectedDay = day.day
                            dismiss()
                        } label: {
                            DaySummaryView(day: day)
                        }
                        .tint(.primary)
                    } header: {
                        HStack {
                            Text(day.day.formatted(.dateTime.weekday(.wide).day().month(.abbreviated).locale(appLocale)))
                            if calendar.isDateInToday(day.day) {
                                Text("Today").foregroundStyle(.tint)
                            }
                        }
                    }
                }
            }
            .navigationTitle(rangeText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button { shift(by: -7) } label: { Image(systemName: "chevron.left") }
                    Spacer()
                    if !Week.days(containing: weekOf).contains(where: calendar.isDateInToday) {
                        Button("This week") { weekOf = Date() }
                    }
                    Spacer()
                    Button { shift(by: 7) } label: { Image(systemName: "chevron.right") }
                }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.bold()).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func hoursText(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }

    private func shift(by days: Int) {
        if let d = calendar.date(byAdding: .day, value: days, to: weekOf) { weekOf = d }
    }
}

/// Compact list of one day's classes, plans, reminders, deadlines and open to-dos.
private struct DaySummaryView: View {
    @Environment(AppStore.self) private var store
    let day: DayOverview

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if day.isEmpty {
                Text("Free").foregroundStyle(.secondary)
            }
            ForEach(day.agenda) { entry in
                switch entry {
                case .classSession(let s):
                    line(time: "\(s.start.text)–\(s.end.text)",
                         color: subjectColor(store.colorIndex(for: s.subjectID)),
                         text: [s.subjectName, s.slot.kind.label, s.room].filter { !$0.isEmpty }.joined(separator: " · "),
                         struck: s.status == .cancelled,
                         badge: s.status == .changed ? "changed" : (s.status == .cancelled ? "cancelled" : nil))
                case .event(let e):
                    line(time: "\(TimeOfDay(e.start).text)–\(TimeOfDay(e.end).text)", color: Theme.plan, text: e.title)
                case .reminder(let r):
                    line(time: TimeOfDay(r.date).text, color: Theme.reminder, text: "🔔 \(r.title)", struck: r.isDone)
                }
            }
            ForEach(day.due) { item in
                line(time: "Due", color: .red,
                     text: [item.title, store.subjectName(for: item.subjectID)].compactMap { $0 }.joined(separator: " · "))
            }
            if day.openTodos > 0 {
                Text(day.openTodos == 1 ? "1 open to-do" : "\(day.openTodos) open to-dos")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func line(time: String, color: Color, text: String,
                      struck: Bool = false, badge: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            RoundedRectangle(cornerRadius: 1.5).fill(color).frame(width: 3, height: 14)
            Text(time)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 78, alignment: .leading)
            Text(text)
                .font(.subheadline)
                .strikethrough(struck)
                .foregroundStyle(struck ? Color.secondary : Color.primary)
                .lineLimit(1)
            if let badge {
                Text(badge)
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
        }
    }
}
#endif
