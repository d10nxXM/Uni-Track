#if canImport(WidgetKit) && os(iOS)
import WidgetKit
import SwiftUI
import DionCore
import DionTheme

@main
struct DionWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Today", provider: Provider()) { entry in
            TodayWidgetView(entry: entry)
                .environment(\.locale, Locale(identifier: "en_GB"))
        }
        .configurationDisplayName("DionOS")
        .description("Your next class, deadlines and open to-dos.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: Timeline

struct Entry: TimelineEntry {
    var date: Date
    /// Nil when the app hasn't shared its data yet.
    var snapshot: WidgetSnapshot?
    /// Subject id → color index, same order as the app.
    var colorIndex: [UUID: Int] = [:]
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: Date(), snapshot: WidgetSnapshot(upcoming: [], due: [], openTodos: 0))
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (Entry) -> Void) {
        completion(entry(at: Date(), data: loadData()))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<Entry>) -> Void) {
        let now = Date()
        guard let data = loadData() else {
            completion(Timeline(entries: [entry(at: now, data: nil)], policy: .after(now.addingTimeInterval(1800))))
            return
        }
        // One entry now and one each time something starts or ends, so "Now" / "Next" stay right
        // without the app running. Ask again after the last one.
        let dates = [now] + data.widgetRefreshDates(now: now)
        let entries = dates.map { entry(at: $0, data: data) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func loadData() -> AppData? {
        guard let url = SharedContainer.fileURL, FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try? Storage(fileURL: url).load()
    }

    private func entry(at date: Date, data: AppData?) -> Entry {
        guard let data else { return Entry(date: date, snapshot: nil) }
        let colors = Dictionary(uniqueKeysWithValues: data.subjects.enumerated().map { ($1.id, $0) })
        return Entry(date: date, snapshot: data.widgetSnapshot(now: date), colorIndex: colors)
    }
}

// MARK: Views


struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                switch family {
                case .systemMedium: medium(snapshot)
                case .accessoryRectangular: rectangular(snapshot)
                case .accessoryInline: inline(snapshot)
                default: small(snapshot)
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("DionOS").font(.headline)
                    Text("Open the app once to show your classes here.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .containerBackground(for: .widget) {
            // A hint of the app's indigo instead of plain grey.
            LinearGradient(colors: [Theme.indigo.opacity(0.16), Theme.teal.opacity(0.08)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .tint(Theme.accent)
    }

    // MARK: Families

    private func small(_ s: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let item = s.upcoming.first {
                itemView(item, detailed: true)
            } else {
                Text("Nothing coming up").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let due = s.due.first {
                dueLine(due)
            }
            if s.openTodos > 0 {
                todoLine(s.openTodos)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func medium(_ s: WidgetSnapshot) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                if s.upcoming.isEmpty {
                    Text("Nothing coming up").font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(Array(s.upcoming.prefix(3))) { item in
                    itemView(item, detailed: false)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                Text("DUE").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                if s.due.isEmpty {
                    Text("Nothing in the next 2 weeks").font(.caption).foregroundStyle(.secondary)
                }
                ForEach(s.due) { dueLine($0) }
                Spacer(minLength: 0)
                if s.openTodos > 0 { todoLine(s.openTodos) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func rectangular(_ s: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            if let item = s.upcoming.first {
                Text(whenText(item)).font(.caption2.weight(.semibold))
                Text(item.title).font(.headline).lineLimit(1)
                Text(item.subtitle).font(.caption2).lineLimit(1)
            } else if let due = s.due.first {
                Text("Due \(daysLeftText(due.daysLeft(from: entry.date)).lowercased())").font(.caption2)
                Text(due.title).font(.headline).lineLimit(1)
            } else {
                Text("Nothing coming up").font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inline(_ s: WidgetSnapshot) -> some View {
        if let item = s.upcoming.first {
            Text("\(whenText(item)) · \(item.title)")
        } else {
            Text("Nothing coming up")
        }
    }

    // MARK: Pieces

    private func itemView(_ item: UpcomingItem, detailed: Bool) -> some View {
        HStack(alignment: .top, spacing: 6) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(color(for: item))
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 1) {
                Text(whenText(item))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(item.isNow(entry.date) ? Color.red : Color.secondary)
                Text(item.title)
                    .font(detailed ? .headline : .subheadline.weight(.medium))
                    .lineLimit(detailed ? 2 : 1)
                if detailed || !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func dueLine(_ item: DueItem) -> some View {
        let days = item.daysLeft(from: entry.date)
        return HStack(spacing: 4) {
            Text(item.title).lineLimit(1)
            Spacer(minLength: 2)
            Text(daysLeftText(days))
                .foregroundStyle(days <= 3 ? Color.red : Color.secondary)
                .fontWeight(days <= 3 ? .semibold : .regular)
        }
        .font(.caption2)
    }

    private func todoLine(_ count: Int) -> some View {
        Label(count == 1 ? "1 to-do" : "\(count) to-dos", systemImage: "checklist")
            .font(.caption2)
            .foregroundStyle(.secondary)
    }

    /// "Now · until 12:00", "14:00–16:00", "Tomorrow 08:00", "Wed 10:15".
    private func whenText(_ item: UpcomingItem) -> String {
        let cal = Calendar.current
        let time = { (d: Date) in d.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute().locale(Locale(identifier: "en_GB"))) }
        if item.isNow(entry.date), let end = item.end { return "Now · until \(time(end))" }
        let range = item.end.map { "\(time(item.start))–\(time($0))" } ?? time(item.start)
        if cal.isDate(item.start, inSameDayAs: entry.date) { return range }
        if let tomorrow = cal.date(byAdding: .day, value: 1, to: entry.date), cal.isDate(item.start, inSameDayAs: tomorrow) {
            return "Tomorrow \(time(item.start))"
        }
        return "\(item.start.formatted(.dateTime.weekday(.abbreviated).locale(Locale(identifier: "en_GB")))) \(time(item.start))"
    }

    private func color(for item: UpcomingItem) -> Color {
        switch item.entry {
        case .classSession(let s): Theme.subject(entry.colorIndex[s.subjectID] ?? 0)
        case .event: Theme.plan
        case .reminder: Theme.reminder
        }
    }
}
#endif
