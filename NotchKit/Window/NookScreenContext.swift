import Observation

/// Per-window display state for the SwiftUI tree. Each mirrored nook has its
/// own, so a nook on an external display draws that display's notch rather than
/// the preferred screen's. Mutated in place when the window is relocated.
@MainActor
@Observable
final class NookScreenContext {
    var geometry: NotchGeometry

    init(geometry: NotchGeometry) {
        self.geometry = geometry
    }
}
