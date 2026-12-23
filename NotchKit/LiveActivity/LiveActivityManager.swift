import Foundation
import Observation
import os

/// Manages which live activities are currently visible on the closed/hovering notch.
/// Widgets that have meaningful live activity views get shown as compact indicators
/// flanking the notch shape.
@Observable
final class LiveActivityManager {

    /// Which widget live activities are currently active (have content to show).
    var activeActivities: [WidgetIdentifier] = []

    private let registry: WidgetRegistry

    init(registry: WidgetRegistry) {
        self.registry = registry
    }

    /// Refresh which widgets have active live activity content.
    /// Called periodically and on state changes.
    func refresh() {
        activeActivities = registry.enabledOrder.filter { id in
            registry.metadata(for: id)?.supportsLiveActivity == true
        }
    }
}
