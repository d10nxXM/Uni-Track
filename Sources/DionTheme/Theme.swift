#if canImport(SwiftUI) && canImport(UIKit)
import SwiftUI
import UIKit

/// DionOS colors, shared by the app and the widget. Taken from the app icon: indigo, teal and amber.
/// Every custom color has a light and a dark value; the rest are system colors that adapt by themselves.
public enum Theme {
    /// Buttons, tabs, selection.
    public static let accent = indigo
    public static let indigo = Color(light: (79, 70, 229), dark: (129, 140, 248))
    public static let teal = Color(light: (13, 148, 136), dark: (45, 212, 191))
    public static let amber = Color(light: (217, 119, 6), dark: (251, 191, 36))

    /// Own plans (events).
    public static let plan = teal
    /// Reminders and habits.
    public static let reminder = amber
    public static let habit = amber

    /// Subject colors by position in the subject list. Avoids teal and amber, which mean plans and reminders.
    public static let subjects: [Color] = [.blue, .orange, .green, .purple, .pink, .cyan, .indigo, .yellow]

    public static func subject(_ index: Int) -> Color {
        subjects[((index % subjects.count) + subjects.count) % subjects.count]
    }

    /// Color for a countdown: red within 3 days, orange within a week, indigo after that.
    public static func urgency(daysLeft: Int) -> Color {
        daysLeft <= 3 ? .red : (daysLeft <= 7 ? .orange : indigo)
    }

    // MARK: Time of day

    public enum DayPart: Sendable {
        case morning, afternoon, evening, night

        public init(_ date: Date, calendar: Calendar = .current) {
            switch calendar.component(.hour, from: date) {
            case 5..<12: self = .morning
            case 12..<17: self = .afternoon
            case 17..<22: self = .evening
            default: self = .night
            }
        }

        public var greeting: String {
            switch self {
            case .morning: "Good morning"
            case .afternoon: "Good afternoon"
            case .evening: "Good evening"
            case .night: "Good night"
            }
        }

        /// Sky colors for the top of Today: sunrise, daylight, dusk, night.
        public var colors: [Color] {
            switch self {
            case .morning: [Color(rgb: (251, 191, 36)), Color(rgb: (244, 114, 182))]
            case .afternoon: [Color(rgb: (45, 212, 191)), Color(rgb: (56, 189, 248))]
            case .evening: [Color(rgb: (129, 140, 248)), Color(rgb: (217, 70, 239))]
            case .night: [Color(rgb: (79, 70, 229)), Color(rgb: (30, 58, 138))]
            }
        }
    }
}

// MARK: Tab colors

extension Theme {
    /// Each tab has its own wash at the top: Today follows the sky, Uni is indigo→purple, Study pink→orange,
    /// Notes teal→lime.
    public static let uniWash: [Color] = [Color(rgb: (99, 102, 241)), Color(rgb: (168, 85, 247))]
    public static let notesWash: [Color] = [Color(rgb: (45, 212, 191)), Color(rgb: (163, 230, 53))]
    /// Study: warm pink→orange, for energy.
    public static let studyWash: [Color] = [Color(rgb: (244, 114, 182)), Color(rgb: (251, 146, 60))]
    public static let study = Color(light: (219, 39, 119), dark: (244, 114, 182))

    /// A subject page's wash: its color, fading out.
    public static func subjectWash(_ color: Color) -> [Color] { [color, color.opacity(0.4)] }
}

/// A soft gradient across the top of a screen that fades into the grouped list background.
/// Use with `.scrollContentBackground(.hidden)` on the list.
public struct WashBackground: View {
    @Environment(\.colorScheme) private var scheme
    let colors: [Color]
    var height: CGFloat

    public init(colors: [Color], height: CGFloat = 420) {
        self.colors = colors; self.height = height
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Color(.systemGroupedBackground)
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                .opacity(scheme == .dark ? 0.45 : 0.38)
                .frame(height: height)
                .mask(LinearGradient(colors: [.black, .black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom))
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// The list shows `colors` as a wash at the top instead of plain grey.
    public func washBackground(_ colors: [Color]) -> some View {
        scrollContentBackground(.hidden).background { WashBackground(colors: colors) }
    }
}

extension Color {
    init(rgb: (Int, Int, Int)) {
        self.init(red: Double(rgb.0) / 255, green: Double(rgb.1) / 255, blue: Double(rgb.2) / 255)
    }

    /// A color with separate light and dark mode values.
    init(light: (Int, Int, Int), dark: (Int, Int, Int)) {
        self.init(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(c.0) / 255, green: CGFloat(c.1) / 255, blue: CGFloat(c.2) / 255, alpha: 1)
        })
    }
}

extension View {
    /// A list row filled with a soft wash of `color` (stronger in dark mode, where tints read weaker).
    public func tintedRow(_ color: Color) -> some View {
        modifier(TintedRow(color: color))
    }
}

private struct TintedRow: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    let color: Color

    func body(content: Content) -> some View {
        content.listRowBackground(
            ZStack {
                Color(.secondarySystemGroupedBackground)
                color.opacity(scheme == .dark ? 0.22 : 0.12)
            }
        )
    }
}
#endif
