import AppKit
import Foundation

/// 10 animation styles for the notch hover and open/close transitions.
/// Each style has distinct hover behavior, timing, and open animation character.
enum AnimationStyle: String, CaseIterable, Identifiable, Codable {
    case smooth
    case snappy
    case bouncy
    case elastic
    case slide
    case zippy
    case gentle
    case pop
    case cinematic
    case instant

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .smooth: "Smooth"
        case .snappy: "Snappy"
        case .bouncy: "Bouncy"
        case .elastic: "Elastic"
        case .slide: "Slide"
        case .zippy: "Zippy"
        case .gentle: "Gentle"
        case .pop: "Pop"
        case .cinematic: "Cinematic"
        case .instant: "Instant"
        }
    }

    var description: String {
        switch self {
        case .smooth: "Soft expansion, gentle ease"
        case .snappy: "Quick snap, sharp stop"
        case .bouncy: "Overshoots and bounces"
        case .elastic: "Wobbly spring"
        case .slide: "Mechanical slide down"
        case .zippy: "Blink-fast"
        case .gentle: "Slow, dreamy float"
        case .pop: "Explosive burst"
        case .cinematic: "Dramatic slow-mo"
        case .instant: "No animation"
        }
    }

    // MARK: - Hover Parameters

    /// How much wider the notch gets on hover (total extra width, split each side).
    var hoverExtraWidth: CGFloat {
        switch self {
        case .smooth: 80
        case .snappy: 60
        case .bouncy: 100
        case .elastic: 110
        case .slide: 70
        case .zippy: 50
        case .gentle: 90
        case .pop: 120
        case .cinematic: 100
        case .instant: 60
        }
    }

    /// How much taller the notch gets on hover.
    var hoverExtraHeight: CGFloat {
        switch self {
        case .smooth: 14
        case .snappy: 10
        case .bouncy: 20
        case .elastic: 22
        case .slide: 16
        case .zippy: 8
        case .gentle: 18
        case .pop: 24
        case .cinematic: 20
        case .instant: 8
        }
    }

    // MARK: - Hover Timing

    var hoverDuration: TimeInterval {
        switch self {
        case .smooth: 0.3
        case .snappy: 0.12
        case .bouncy: 0.5
        case .elastic: 0.6
        case .slide: 0.25
        case .zippy: 0.08
        case .gentle: 0.6
        case .pop: 0.15
        case .cinematic: 0.7
        case .instant: 0.01
        }
    }

    var hoverTimingFunction: CAMediaTimingFunction {
        switch self {
        case .smooth: CAMediaTimingFunction(name: .easeInEaseOut)
        case .snappy: CAMediaTimingFunction(controlPoints: 0.1, 0.9, 0.2, 1.0)
        case .bouncy: CAMediaTimingFunction(controlPoints: 0.2, 1.4, 0.4, 1.0)
        case .elastic: CAMediaTimingFunction(controlPoints: 0.15, 1.6, 0.3, 0.85)
        case .slide: CAMediaTimingFunction(name: .linear)
        case .zippy: CAMediaTimingFunction(controlPoints: 0.0, 0.0, 0.1, 1.0)
        case .gentle: CAMediaTimingFunction(controlPoints: 0.4, 0.0, 0.2, 1.0)
        case .pop: CAMediaTimingFunction(controlPoints: 0.0, 0.9, 0.1, 1.0)
        case .cinematic: CAMediaTimingFunction(controlPoints: 0.7, 0.0, 0.3, 1.0)
        case .instant: CAMediaTimingFunction(name: .default)
        }
    }

    // MARK: - Open/Close Timing

    var openDuration: TimeInterval {
        switch self {
        case .smooth: 0.35
        case .snappy: 0.18
        case .bouncy: 0.5
        case .elastic: 0.65
        case .slide: 0.3
        case .zippy: 0.1
        case .gentle: 0.7
        case .pop: 0.2
        case .cinematic: 0.8
        case .instant: 0.01
        }
    }

    var closeDuration: TimeInterval {
        switch self {
        case .smooth: 0.25
        case .snappy: 0.12
        case .bouncy: 0.35
        case .elastic: 0.4
        case .slide: 0.2
        case .zippy: 0.08
        case .gentle: 0.5
        case .pop: 0.15
        case .cinematic: 0.6
        case .instant: 0.01
        }
    }

    var openTimingFunction: CAMediaTimingFunction {
        switch self {
        case .smooth: CAMediaTimingFunction(name: .easeInEaseOut)
        case .snappy: CAMediaTimingFunction(controlPoints: 0.1, 0.9, 0.2, 1.0)
        case .bouncy: CAMediaTimingFunction(controlPoints: 0.25, 1.5, 0.5, 1.0)
        case .elastic: CAMediaTimingFunction(controlPoints: 0.2, 1.8, 0.3, 0.8)
        case .slide: CAMediaTimingFunction(name: .linear)
        case .zippy: CAMediaTimingFunction(controlPoints: 0.0, 0.0, 0.15, 1.0)
        case .gentle: CAMediaTimingFunction(controlPoints: 0.35, 0.0, 0.15, 1.0)
        case .pop: CAMediaTimingFunction(controlPoints: 0.0, 0.85, 0.05, 1.0)
        case .cinematic: CAMediaTimingFunction(controlPoints: 0.65, 0.0, 0.35, 1.0)
        case .instant: CAMediaTimingFunction(name: .default)
        }
    }

    /// Whether this style uses a multi-step bounce for open/close and hover.
    var usesBounce: Bool {
        self == .bouncy || self == .elastic || self == .pop
    }

    /// Overshoot factor for bounce styles.
    var overshootFactor: CGFloat {
        switch self {
        case .bouncy: 0.04
        case .elastic: 0.07
        case .pop: 0.05
        default: 0
        }
    }

    static var current: AnimationStyle {
        let raw = UserDefaults.standard.string(forKey: "animationStyle") ?? "smooth"
        return AnimationStyle(rawValue: raw) ?? .smooth
    }
}
