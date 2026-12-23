import SwiftUI

/// Centralized design tokens for visual consistency across the app.
/// Migrate hardcoded values to these tokens incrementally as files are touched.
enum DesignTokens {

    // MARK: - Opacity

    /// Primary interactive elements, icons in active state
    static let opacityPrimary: Double = 1.0
    /// Secondary text, inactive icons, subtle controls
    static let opacitySecondary: Double = 0.5
    /// Tertiary text, placeholder content
    static let opacityTertiary: Double = 0.3
    /// Disabled controls, hidden widget icons
    static let opacityDisabled: Double = 0.12
    /// Subtle background fills (widget containers)
    static let backgroundSubtle: Double = 0.04
    /// Medium background fills (cards, rows)
    static let backgroundMedium: Double = 0.06
    /// Elevated background fills (hover states, active cards)
    static let backgroundElevated: Double = 0.1

    // MARK: - Animation Springs

    /// Micro-interactions: toggles, resize handles, small state changes
    static let springFast = Animation.spring(response: 0.2, dampingFraction: 0.85)
    /// Standard UI transitions: panel reveals, widget toggles
    static let springDefault = Animation.spring(response: 0.3, dampingFraction: 0.8)
    /// Large layout shifts: widget reorder, nook resize
    static let springSlow = Animation.spring(response: 0.35, dampingFraction: 0.8)
}

// MARK: - Widget Button Style

/// Provides press feedback for interactive elements inside widgets.
/// Applies scale + opacity change on press with a fast animation.
struct WidgetButtonStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .opacity(configuration.isPressed ? 0.7 : 1.0)
            .animation(DesignTokens.springFast, value: configuration.isPressed)
    }
}
