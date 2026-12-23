import SwiftUI

/// Horizontal strip of compact live activity views rendered on the closed/hovering notch.
/// Appears below the notch shape, showing mini info from active widgets.
struct LiveActivityBar: View {

    @Environment(WidgetRegistry.self) private var registry
    @Environment(LiveActivityManager.self) private var liveActivityManager

    var body: some View {
        let activities = liveActivityManager.activeActivities

        if activities.isEmpty {
            EmptyView()
        } else {
            HStack(spacing: 12) {
                ForEach(activities, id: \.self) { widgetId in
                    if let entry = registry.registered[widgetId] {
                        let context = WidgetContext(identifier: widgetId)
                        entry.widget.liveActivityView(context: context)
                            .transition(.opacity.combined(with: .scale(scale: 0.8)))
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .animation(DesignTokens.springDefault, value: activities)
        }
    }
}
