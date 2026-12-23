import SwiftUI

// MARK: - Reduce Motion

/// Checks if the user has Reduce Motion enabled.
/// Use this to disable animations system-wide.
struct ReduceMotionKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    var prefersReducedMotion: Bool {
        get { self[ReduceMotionKey.self] }
        set { self[ReduceMotionKey.self] = newValue }
    }
}

/// View modifier that conditionally disables animation when Reduce Motion is on.
struct ConditionalAnimationModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    let animation: Animation?

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: UUID())
    }
}

extension View {
    /// Apply animation only when Reduce Motion is off.
    func animateUnlessReduced(_ animation: Animation?) -> some View {
        modifier(ConditionalAnimationModifier(animation: animation))
    }
}
