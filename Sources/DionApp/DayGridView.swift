#if canImport(SwiftUI)
import SwiftUI
import DionCore
import DionTheme

/// The day as an hour grid: classes and plans as blocks, reminders as markers, a line for now.
struct DayGridView: View {
    @Environment(AppStore.self) private var store
    let timeline: DayTimeline
    let isToday: Bool
    let onTap: (AgendaEntry) -> Void

    private let hourHeight: CGFloat = 56
    private let labelWidth: CGFloat = 44
    private var hours: [Int] { Array(timeline.firstHour...timeline.lastHour) }
    private var gridHeight: CGFloat { CGFloat(timeline.lastHour - timeline.firstHour) * hourHeight }

    private func y(_ minute: Int) -> CGFloat {
        CGFloat(minute - timeline.firstHour * 60) / 60 * hourHeight
    }

    var body: some View {
        GeometryReader { geo in
            let columnArea = geo.size.width - labelWidth
            ZStack(alignment: .topLeading) {
                ForEach(hours, id: \.self) { hour in
                    hourLine(hour)
                        .offset(y: y(hour * 60))
                }

                ForEach(timeline.blocks) { block in
                    let width = columnArea / CGFloat(block.columns)
                    Button { onTap(block.entry) } label: {
                        BlockView(entry: block.entry, minutes: block.end - block.start)
                    }
                    .buttonStyle(.pressable)
                    .frame(width: width - 3, height: max(y(block.end) - y(block.start) - 2, 18))
                    .offset(x: labelWidth + width * CGFloat(block.column), y: y(block.start) + 1)
                }

                ForEach(timeline.markers) { marker in
                    Button { onTap(.reminder(marker.reminder)) } label: {
                        markerView(marker.reminder)
                    }
                    .buttonStyle(.pressable)
                    .frame(width: columnArea, alignment: .trailing)
                    .offset(x: labelWidth, y: y(marker.minute) - 9)
                }

                if isToday {
                    TimelineView(.everyMinute) { context in
                        let minute = TimeOfDay(context.date).minutes
                        if minute >= timeline.firstHour * 60 && minute <= timeline.lastHour * 60 {
                            nowLine.offset(x: labelWidth - 4, y: y(minute) - 4)
                        }
                    }
                }
            }
        }
        .frame(height: gridHeight + 8)
        .padding(.vertical, 8)
    }

    private func hourLine(_ hour: Int) -> some View {
        HStack(alignment: .center, spacing: 4) {
            Text(String(format: "%02d:00", hour % 24))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: labelWidth - 4, alignment: .leading)
            Rectangle().fill(Color.secondary.opacity(0.25)).frame(height: 0.5)
        }
        .frame(height: 1)
    }

    private var nowLine: some View {
        HStack(spacing: 0) {
            Circle().fill(.red).frame(width: 8, height: 8)
            Rectangle().fill(.red).frame(height: 1.5)
        }
        .frame(height: 8)
        .allowsHitTesting(false)
    }

    private func markerView(_ reminder: Reminder) -> some View {
        HStack(spacing: 4) {
            Image(systemName: reminder.isDone ? "bell.slash" : "bell.fill")
            Text("\(TimeOfDay(reminder.date).text) \(reminder.title)")
                .lineLimit(1)
                .strikethrough(reminder.isDone)
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(.white)
        .padding(.horizontal, 6)
        .frame(height: 18)
        .background(Theme.reminder.opacity(reminder.isDone ? 0.5 : 1), in: Capsule())
    }
}

private struct BlockView: View {
    @Environment(AppStore.self) private var store
    let entry: AgendaEntry
    let minutes: Int

    private var color: Color {
        switch entry {
        case .classSession(let s): subjectColor(store.colorIndex(for: s.subjectID))
        case .event: Theme.plan
        case .reminder: Theme.reminder
        }
    }

    private var isCancelled: Bool {
        if case .classSession(let s) = entry { return s.status == .cancelled }
        return false
    }

    private var title: String {
        switch entry {
        case .classSession(let s): s.subjectName
        case .event(let e): e.title
        case .reminder(let r): r.title
        }
    }

    private var detail: String {
        switch entry {
        case .classSession(let s):
            var parts = ["\(s.start.text)–\(s.end.text)", s.slot.kind.label, s.room]
            if s.status == .cancelled { parts.insert("Cancelled", at: 0) }
            if s.status == .changed { parts.insert("Changed", at: 0) }
            return parts.filter { !$0.isEmpty }.joined(separator: " · ")
        case .event(let e):
            return "\(TimeOfDay(e.start).text)–\(TimeOfDay(e.end).text)"
        case .reminder(let r):
            return TimeOfDay(r.date).text
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            Rectangle().fill(color).frame(width: 3)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .strikethrough(isCancelled)
                    .lineLimit(minutes >= 60 ? 2 : 1)
                if minutes >= 40 {
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 3)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(color.opacity(isCancelled ? 0.07 : 0.18))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .opacity(isCancelled ? 0.6 : 1)
        .contentShape(Rectangle())
    }
}
#endif
