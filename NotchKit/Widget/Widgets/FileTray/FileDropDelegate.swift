import SwiftUI
import AppKit

/// Wraps SwiftUI content inside a native NSView that implements NSDraggingDestination.
/// SwiftUI's .onDrop doesn't work in borderless overlay windows.
struct NativeDropWrapper<Content: View>: NSViewRepresentable {

    let onDrop: ([URL]) -> Void
    @Binding var isTargeted: Bool
    @ViewBuilder let content: () -> Content

    func makeNSView(context: Context) -> DropTargetNSView {
        let dropView = DropTargetNSView()
        dropView.dropHandler = onDrop
        dropView.targetHandler = { targeted in
            DispatchQueue.main.async { self.isTargeted = targeted }
        }
        dropView.registerForDraggedTypes([.fileURL])

        let hosting = NSHostingView(rootView: AnyView(content()))
        hosting.translatesAutoresizingMaskIntoConstraints = false
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = .clear
        dropView.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.topAnchor.constraint(equalTo: dropView.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: dropView.bottomAnchor),
            hosting.leadingAnchor.constraint(equalTo: dropView.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: dropView.trailingAnchor)
        ])

        context.coordinator.hosting = hosting
        return dropView
    }

    func updateNSView(_ nsView: DropTargetNSView, context: Context) {
        nsView.dropHandler = onDrop
        context.coordinator.hosting?.rootView = AnyView(content())
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var hosting: NSHostingView<AnyView>?
    }
}

/// Pure AppKit NSView that accepts file drops.
final class DropTargetNSView: NSView {
    var dropHandler: (([URL]) -> Void)?
    var targetHandler: ((Bool) -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if hasFileURLs(sender) {
            targetHandler?(true)
            return .copy
        }
        return []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        hasFileURLs(sender) ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        targetHandler?(false)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool { true }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        targetHandler?(false)
        guard let urls = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL], !urls.isEmpty else {
            return false
        }
        dropHandler?(urls)
        return true
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        targetHandler?(false)
    }

    private func hasFileURLs(_ sender: NSDraggingInfo) -> Bool {
        sender.draggingPasteboard.canReadObject(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        )
    }
}
