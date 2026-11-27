import Foundation

/// A block on the day's hour grid, with its column when blocks overlap.
public struct TimelineBlock: Identifiable, Hashable, Sendable {
    public var entry: AgendaEntry
    /// Minutes since midnight.
    public var start: Int
    public var end: Int
    /// Column of this block and the number of columns in its group of overlapping blocks.
    public var column: Int
    public var columns: Int

    public var id: String { entry.id }
}

/// A reminder is a point in time, shown as a marker instead of a block.
public struct TimelineMarker: Identifiable, Hashable, Sendable {
    public var reminder: Reminder
    public var minute: Int
    public var id: UUID { reminder.id }
}

public struct DayTimeline: Hashable, Sendable {
    public var blocks: [TimelineBlock]
    public var markers: [TimelineMarker]
    /// Hours to show: from `firstHour`:00 up to `lastHour`:00.
    public var firstHour: Int
    public var lastHour: Int
}

public enum TimelineLayout {
    /// Blocks shorter than this still get room for their title.
    public static let minimumMinutes = 20

    public static func make(agenda: [AgendaEntry], on day: Date, calendar: Calendar = .current,
                            defaultHours: ClosedRange<Int> = 8...18) -> DayTimeline {
        var spans: [(entry: AgendaEntry, start: Int, end: Int)] = []
        var markers: [TimelineMarker] = []
        let dayStart = calendar.startOfDay(for: day)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart

        for entry in agenda {
            switch entry {
            case .classSession(let s):
                spans.append((entry, s.start.minutes, s.end.minutes))
            case .event(let e):
                // Plans running past midnight end at the bottom of the grid.
                let start = e.start <= dayStart ? 0 : TimeOfDay(e.start, calendar: calendar).minutes
                let end = e.end >= dayEnd ? 24 * 60 : TimeOfDay(e.end, calendar: calendar).minutes
                spans.append((entry, start, end))
            case .reminder(let r):
                markers.append(TimelineMarker(reminder: r, minute: TimeOfDay(r.date, calendar: calendar).minutes))
            }
        }

        let blocks = layout(spans.map { ($0.entry, $0.start, max($0.end, $0.start + minimumMinutes)) })

        let starts = blocks.map(\.start) + markers.map(\.minute)
        let ends = blocks.map(\.end) + markers.map { $0.minute + 30 }
        let first = min(defaultHours.lowerBound, (starts.min() ?? 24 * 60) / 60)
        let last = max(defaultHours.upperBound, ((ends.max() ?? 0) + 59) / 60)
        return DayTimeline(blocks: blocks, markers: markers.sorted { $0.minute < $1.minute },
                           firstHour: first, lastHour: min(last, 24))
    }

    /// Splits overlapping blocks into side-by-side columns. Blocks that overlap (directly or
    /// through a chain) share a group, and every block in a group gets the group's column count.
    static func layout(_ spans: [(entry: AgendaEntry, start: Int, end: Int)]) -> [TimelineBlock] {
        let sorted = spans.enumerated().sorted {
            ($0.element.start, -$0.element.end, $0.offset) < ($1.element.start, -$1.element.end, $1.offset)
        }.map(\.element)

        var result: [TimelineBlock] = []
        var group: [TimelineBlock] = []
        var columnEnds: [Int] = []
        var groupEnd = Int.min

        func closeGroup() {
            let count = columnEnds.count
            result += group.map { var b = $0; b.columns = count; return b }
            group = []; columnEnds = []
        }

        for span in sorted {
            if span.start >= groupEnd { closeGroup() }
            let column = columnEnds.firstIndex { $0 <= span.start } ?? columnEnds.count
            if column == columnEnds.count { columnEnds.append(span.end) } else { columnEnds[column] = span.end }
            group.append(TimelineBlock(entry: span.entry, start: span.start, end: span.end, column: column, columns: 1))
            groupEnd = max(groupEnd == Int.min ? span.end : groupEnd, span.end)
        }
        closeGroup()
        return result
    }
}
