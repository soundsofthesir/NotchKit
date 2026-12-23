import AppKit
import SwiftUI

/// Wraps a single widget inside the nook grid. Provides the widget context,
/// a consistent frame, and visual container styling.
///
/// Includes a `HorizontalScrollGuard` so that no widget content (built-in,
/// web plugin, or future native plugin) can capture horizontal scroll events
/// that belong to the nook's side-to-side scroller.
struct WidgetContainerView: View {

    let widget: AnyNookWidget
    /// False while the nook is closed: the widget stays mounted but hidden.
    let isInteractive: Bool
    @State private var context: WidgetContext

    @AppStorage("widgetCornerRadius") private var cornerRadius: Double = 12
    @AppStorage("widgetBackgroundOpacity") private var backgroundOpacity: Double = 0.06

    init(widget: AnyNookWidget, isInteractive: Bool = true) {
        self.widget = widget
        self.isInteractive = isInteractive
        self._context = State(initialValue: WidgetContext(identifier: widget.identifier))
    }

    var body: some View {
        HorizontalScrollGuard(name: widget.identifier.rawValue, isInteractive: isInteractive) {
            widget.body(context: context)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.white.opacity(backgroundOpacity))
        )
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

// MARK: - Horizontal Scroll Guard

/// An NSView wrapper that intercepts scroll events from child views and forwards
/// any horizontal component to the parent (the nook's horizontal ScrollView).
/// Vertical scrolling inside the widget is still allowed.
struct HorizontalScrollGuard<Content: View>: NSViewRepresentable {

    let content: Content
    /// Identifies this guard's widget in the `Widget Host` signpost.
    let name: String
    /// When false the whole hosted subtree refuses hit tests. SwiftUI's
    /// `allowsHitTesting(false)` isn't relied on to reach across into this
    /// separate NSHostingView.
    let isInteractive: Bool

    init(name: String = "", isInteractive: Bool = true, @ViewBuilder content: () -> Content) {
        self.name = name
        self.isInteractive = isInteractive
        self.content = content()
    }

    func makeNSView(context: Context) -> ScrollGuardView {
        let signposter = NotchSignposts.signposter
        let interval = signposter.beginInterval("Widget Host", id: signposter.makeSignpostID(), "\(name, privacy: .public)")
        defer { signposter.endInterval("Widget Host", interval) }

        let hosting = NSHostingView(rootView: content)
        hosting.translatesAutoresizingMaskIntoConstraints = false

        let guard_ = ScrollGuardView()
        guard_.isInteractive = isInteractive
        guard_.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: guard_.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: guard_.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: guard_.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: guard_.bottomAnchor),
        ])

        return guard_
    }

    func updateNSView(_ nsView: ScrollGuardView, context: Context) {
        nsView.isInteractive = isInteractive
        if let hosting = nsView.subviews.first as? NSHostingView<Content> {
            hosting.rootView = content
        }
    }
}

/// NSView that forwards horizontal scroll events up the responder chain
/// instead of letting child views consume them. Also converts vertical
/// mouse-wheel scrolling to horizontal so regular mice can scroll the nook.
final class ScrollGuardView: NSView {

    var isInteractive = true

    override func hitTest(_ point: NSPoint) -> NSView? {
        isInteractive ? super.hitTest(point) : nil
    }

    private var mouseWheelScrollsHorizontally: Bool {
        UserDefaults.standard.object(forKey: "mouseWheelScrollsHorizontally") as? Bool ?? true
    }

    override func scrollWheel(with event: NSEvent) {
        // Regular mouse wheel: convert vertical → horizontal for the nook scroller
        if mouseWheelScrollsHorizontally,
           event.isMouseWheelScroll,
           abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX),
           let converted = event.convertedToHorizontalScroll() {
            nextResponder?.scrollWheel(with: converted)
            return
        }

        // If the scroll is primarily horizontal, forward to the parent scroller
        if abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) {
            nextResponder?.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }
}

// MARK: - Inner Card Style

/// Reusable card background for rows inside widgets (session cards, port entries, etc).
/// Reads from global settings so inner cards stay consistent with the container.
struct WidgetCardStyle: ViewModifier {

    @AppStorage("widgetCornerRadius") private var outerRadius: Double = 12
    let isActive: Bool

    init(isActive: Bool = false) {
        self.isActive = isActive
    }

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: max(4, outerRadius * 0.5), style: .continuous)
                    .fill(.white.opacity(isActive ? 0.06 : 0.04))
            )
    }
}

extension View {
    /// Applies the standard inner card style used by widget rows.
    func widgetCard(isActive: Bool = false) -> some View {
        modifier(WidgetCardStyle(isActive: isActive))
    }
}
