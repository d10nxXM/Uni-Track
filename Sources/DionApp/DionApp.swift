#if canImport(SwiftUI)
import SwiftUI
import DionCore

@main
struct DionApp: App {
    @State private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
        }
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store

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
    }
}

// MARK: Shared formatting

extension Double {
    /// "18" or "17.5"
    var points: String { formatted(.number.precision(.fractionLength(0...1))) }
}

extension Deadline.Kind {
    var label: String {
        switch self {
        case .colloquium: "Colloquium"
        case .exam: "Exam"
        case .homework: "Homework"
        }
    }
}

func daysLeftText(_ days: Int) -> String {
    switch days {
    case ..<0: "\(-days)d ago"
    case 0: "Today"
    case 1: "Tomorrow"
    default: "\(days) days"
    }
}
#endif
