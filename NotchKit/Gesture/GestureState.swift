import Foundation

/// Tracks the state of a mouse gesture on the notch area.
struct GestureState {

    enum Direction: Equatable {
        case none
        case up
        case down
        case left
        case right
    }

    var direction: Direction = .none
    var startLocation: CGPoint = .zero
    var currentLocation: CGPoint = .zero
    var velocity: CGFloat = 0

    var deltaX: CGFloat { currentLocation.x - startLocation.x }
    var deltaY: CGFloat { currentLocation.y - startLocation.y }
    var distance: CGFloat { hypot(deltaX, deltaY) }

    /// Minimum distance before a gesture is recognized.
    static let minimumDragDistance: CGFloat = 10

    var isSignificant: Bool { distance >= Self.minimumDragDistance }

    mutating func update(location: CGPoint) {
        currentLocation = location

        guard isSignificant else {
            direction = .none
            return
        }

        if abs(deltaX) > abs(deltaY) {
            direction = deltaX > 0 ? .right : .left
        } else {
            direction = deltaY > 0 ? .up : .down  // AppKit: Y increases upward
        }
    }

    mutating func reset() {
        direction = .none
        startLocation = .zero
        currentLocation = .zero
        velocity = 0
    }
}
