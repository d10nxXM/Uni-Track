#if canImport(SwiftUI)
import SwiftUI
import UserNotifications
import DionCore

@main
struct DionApp: App {
    @State private var store = AppStore()

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.locale, appLocale)
        }
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max") }
            UniView()
                .tabItem { Label("Uni", systemImage: "graduationcap") }
            NotesView()
                .tabItem { Label("Notes", systemImage: "note.text") }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { store.lastError != nil },
                set: { if !$0 { store.lastError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.lastError ?? "")
        }
        .task {
            await store.requestNotificationPermission()
        }
        .onChange(of: scenePhase) {
            // Only the nearest notifications are scheduled, so top them up whenever the app is opened.
            // Also refreshes the widget's copy of the data.
            if scenePhase == .active { store.refreshSystemState() }
        }
    }
}

// MARK: Shared formatting

/// The app is in English regardless of the phone's language: 24-hour time, weeks start on Monday.
let appLocale = Locale(identifier: "en_GB")

extension Date {
    /// "Mon 30 Nov"
    var dayLabel: String {
        formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(appLocale))
    }

    /// "30 Nov 2026"
    var dateLabel: String {
        formatted(.dateTime.day().month(.abbreviated).year().locale(appLocale))
    }
}

/// Calendar weekdays (1 = Sunday … 7 = Saturday), listed Monday first.
let weekdaysMondayFirst = [2, 3, 4, 5, 6, 7, 1]

/// Position of a weekday when the week starts on Monday (Monday = 0 … Sunday = 6).
func weekdayOrder(_ weekday: Int) -> Int {
    weekdaysMondayFirst.firstIndex(of: weekday) ?? 0
}

func weekdayName(_ weekday: Int, short: Bool = false) -> String {
    let names = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    let name = names[(weekday - 1 + 7) % 7]
    return short ? String(name.prefix(3)) : name
}

/// Keep in sync with the widget's copy in Sources/DionWidget.
private let subjectColors: [Color] = [.blue, .orange, .green, .purple, .pink, .teal, .indigo, .brown]

func subjectColor(_ index: Int) -> Color {
    subjectColors[index % subjectColors.count]
}

extension TimeOfDay {
    /// For DatePicker bindings: this time on today's date.
    var asDate: Date { date(on: Date()) }
}

extension Double {
    /// "18" or "17.5"
    var points: String { formatted(.number.precision(.fractionLength(0...1))) }
}

#endif
