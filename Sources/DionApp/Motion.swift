#if canImport(SwiftUI)
import SwiftUI

/// Shared motion and feedback, following Apple's fluid-interface guidance (see .claude/skills/apple-design):
/// critically damped springs by default, instant press feedback, haptics only for meaningful moments.
@MainActor
enum Motion {
    /// Default for state changes: a spring with no overshoot, ~0.35 s response.
    static let ui = Animation.smooth(duration: 0.35)
    /// Press feedback has to be immediate.
    static let press = Animation.smooth(duration: 0.12)

    /// Ticks something on or off with the default spring. A light tap confirms completing it
    /// (not undoing it), on the same frame as the visual change.
    static func toggle(becomingDone: Bool, _ change: () -> Void) {
        withAnimation(ui, change)
        if becomingDone { Haptics.completed() }
    }

    /// Records something (e.g. attendance) with the default spring and a light tap.
    static func commit(_ change: () -> Void) {
        withAnimation(ui, change)
        Haptics.completed()
    }
}

@MainActor
enum Haptics {
    static func completed() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func selection() { UISelectionFeedbackGenerator().selectionChanged() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}

/// Custom-drawn buttons respond on touch-down: a slight scale and dim, released with a spring.
/// With Reduce Motion on, only the dim remains.
struct PressableButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}

extension View {
    /// Check marks swap with the system's replace effect instead of jumping.
    func checkTransition() -> some View {
        contentTransition(.symbolEffect(.replace))
    }
}
#endif
