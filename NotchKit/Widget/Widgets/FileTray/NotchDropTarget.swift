import AppKit
import os

/// A separate transparent NSWindow spanning the top edge of the screen.
/// Accepts file drops from Finder. The window is invisible -- all visual
/// feedback comes from the notch expanding via the normal hover animation
/// plus a small "Drop files" label rendered by this view.
///
/// Click pass-through strategy: `ignoresMouseEvents` is `true` by default
/// so clicks always reach apps behind. A global drag monitor flips it to
/// `false` while a drag is in flight, then back to `true` on mouse-up.
final class NotchDropTargetWindow: NSWindow {

    var onFilesDropped: (([URL]) -> Void)?
    var onDragEntered: (() -> Void)?
    var onDragExited: (() -> Void)?

    private var globalDragMonitor: Any?
    private var globalUpMonitor: Any?

    init(notchFrame: NSRect, screenFrame: NSRect) {
        let dropHeight: CGFloat = 80
        let dropZone = NSRect(
            x: screenFrame.minX,
            y: screenFrame.maxY - dropHeight,
            width: screenFrame.width,
            height: dropHeight
        )

        super.init(
            contentRect: dropZone,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // ARC owns this window's lifetime (the controller holds it strongly and
        // clears it in teardown()). Leaving the default isReleasedWhenClosed=true
        // makes close() over-release it — a zombie window that crashes on the
        // next rebuild. This window is torn down alongside NotchWindow on every
        // display-reconfig / wake, so it needs the same guard.
        isReleasedWhenClosed = false
        // Same display-reconfig deadlock guard as NotchWindow.
        animationBehavior = .none
        level = NSWindow.Level(rawValue: 25) // statusBar -- covers notch + receives drags
        ignoresMouseEvents = true

        collectionBehavior = [
            .canJoinAllSpaces,
            .stationary,
            .fullScreenAuxiliary,
            .ignoresCycle
        ]

        isMovable = false
        isMovableByWindowBackground = false

        let dropView = NotchDropView()
        dropView.frame = NSRect(origin: .zero, size: dropZone.size)
        dropView.autoresizingMask = [.width, .height]
        dropView.onFilesDropped = { [weak self] urls in self?.onFilesDropped?(urls) }
        dropView.onDragEntered = { [weak self] in self?.onDragEntered?() }
        dropView.onDragExited = { [weak self] in self?.onDragExited?() }
        dropView.registerForDraggedTypes([
            .fileURL,
            NSPasteboard.PasteboardType("public.file-url"),
            NSPasteboard.PasteboardType("NSFilenamesPboardType")
        ])
        contentView = dropView

        setupDragMonitors()
        Logger.window.info("Drop target at \(dropZone.debugDescription)")
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    func updateFrame(_ newNotchFrame: NSRect, screenFrame: NSRect) {
        let dropHeight: CGFloat = 80
        let dropZone = NSRect(
            x: screenFrame.minX,
            y: screenFrame.maxY - dropHeight,
            width: screenFrame.width,
            height: dropHeight
        )
        setFrame(dropZone, display: true)
    }

    // MARK: - Drag-aware mouse event toggle

    private func setupDragMonitors() {
        // When any drag starts system-wide, enable mouse events so
        // NSDraggingDestination callbacks can fire.
        globalDragMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDragged) { [weak self] _ in
            guard let self, self.ignoresMouseEvents else { return }
            self.ignoresMouseEvents = false
        }
        // When the drag ends, go back to transparent.
        globalUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak self] _ in
            guard let self, !self.ignoresMouseEvents else { return }
            self.ignoresMouseEvents = true
        }
    }

    deinit {
        if let m = globalDragMonitor { NSEvent.removeMonitor(m) }
        if let m = globalUpMonitor { NSEvent.removeMonitor(m) }
    }
}

/// Invisible NSView that accepts file drags. Shows a small label when
/// a drag is active.
final class NotchDropView: NSView {

    var onFilesDropped: (([URL]) -> Void)?
    var onDragEntered: (() -> Void)?
    var onDragExited: (() -> Void)?

    private var isDragActive = false
    private var labelLayer: CATextLayer?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    // MARK: - NSDraggingDestination

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if !isDragActive {
            isDragActive = true
            showLabel()
            onDragEntered?()
        }
        return .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        isDragActive = false
        hideLabel()
        onDragExited?()
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool { true }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        isDragActive = false
        hideLabel()
        onDragExited?()

        let pb = sender.draggingPasteboard

        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            Logger.widget.info("Dropped \(urls.count) file(s) on notch")
            onFilesDropped?(urls)
            return true
        }

        if let filenames = pb.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String] {
            let urls = filenames.map { URL(fileURLWithPath: $0) }
            onFilesDropped?(urls)
            return true
        }

        return false
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        isDragActive = false
        hideLabel()
    }

    // MARK: - Subtle "Drop files" label below the notch

    private func showLabel() {
        guard labelLayer == nil else { return }

        let text = CATextLayer()
        text.string = "  ↓  Drop files  ↓  "
        text.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        text.fontSize = 11
        text.foregroundColor = NSColor.white.withAlphaComponent(0.7).cgColor
        text.backgroundColor = NSColor.black.withAlphaComponent(0.7).cgColor
        text.cornerRadius = 8
        text.alignmentMode = .center
        text.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
        text.isWrapped = false

        let labelWidth: CGFloat = 140
        let labelHeight: CGFloat = 22
        text.frame = NSRect(
            x: (bounds.width - labelWidth) / 2,
            y: 4,
            width: labelWidth,
            height: labelHeight
        )

        text.opacity = 0
        layer?.addSublayer(text)
        self.labelLayer = text

        CATransaction.begin()
        CATransaction.setAnimationDuration(0.2)
        text.opacity = 1
        CATransaction.commit()
    }

    private func hideLabel() {
        guard let label = labelLayer else { return }
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.15)
        CATransaction.setCompletionBlock { label.removeFromSuperlayer() }
        label.opacity = 0
        CATransaction.commit()
        labelLayer = nil
    }
}
