import AppKit
import SwiftUI
import os

/// Manages the notch overlay window for one display. The window is always at
/// full nook size -- all visual animation (hover expansion, open, close) happens
/// in SwiftUI. On display changes the window is moved with `relocate(to:)`,
/// never destroyed and rebuilt.
@MainActor
final class NotchWindowController {

    private var notchWindow: NotchWindow?
    private var dropTargetWindow: NotchDropTargetWindow?
    private var animator: NotchAnimator?
    private var defaultsObserver: NSObjectProtocol?
    private var observationCancelled: Bool = false
    private let appState: AppState
    private let gestureRecognizer = NotchGestureRecognizer()

    private var lastAnimatedState: NotchViewModel.State = .closed

    /// Screen-space rects for this window, derived from its own screen.
    private var placement: NookPlacement?
    /// This window's notch geometry, shared with its SwiftUI tree.
    private let screenContext = NookScreenContext(geometry: .default)

    /// The display this controller's window lives on.
    private(set) var targetDisplayID: CGDirectDisplayID = 0

    init(appState: AppState) {
        self.appState = appState
    }

    // MARK: - Setup

    /// Create the nook windows on `screen`. Call once; use `relocate(to:geometry:)`
    /// for later display changes.
    func setup(on screen: NSScreen, geometry: NotchGeometry) {
        targetDisplayID = screen.displayID
        screenContext.geometry = geometry
        let window = NotchWindow(screen: screen)

        let rootView = NotchView()
            .environment(appState)
            .environment(appState.notchViewModel)
            .environment(appState.widgetRegistry)
            .environment(appState.nowPlayingController)
            .environment(appState.calendarManager)
            .environment(appState.clipboardManager)
            .environment(appState.quickAppsManager)
            .environment(appState.notesManager)
            .environment(appState.pomodoroManager)
            .environment(appState.trayManager)
            .environment(appState.shortcutsManager)
            .environment(appState.cameraManager)
            .environment(appState.weatherManager)
            .environment(appState.systemStatsManager)
            .environment(appState.quickTogglesManager)
            .environment(appState.toolboxManager)
            .environment(appState.liveActivityManager)
            .environment(appState.quickPeekManager)
            .environment(appState.volumeController)
            .environment(appState.powerMonitor)
            .environment(appState.bluetoothMonitor)
            .environment(appState.scrollSyncManager)
            .environment(appState.remoteDesktopManager)
            .environment(appState.protonVPNManager)
            .environment(appState.netMonitorManager)
            .environment(appState.notchLabelManager)
            .environment(screenContext)
            .modelContainer(appState.modelContainer)

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = .clear
        // Do NOT register drag types here -- it intercepts drags
        // before they reach the DropTargetNSView inside the FileTray widget.

        window.contentView = hostingView

        let anim = NotchAnimator(window: window)
        self.animator = anim
        self.notchWindow = window

        let initial = makePlacement(on: screen)
        placement = initial
        window.setFrame(initial.windowFrame, display: true)
        window.orderFrontRegardless()

        // Create the always-active drop target window over the notch.
        // This is a separate transparent window that accepts file drags
        // even when the main overlay has ignoresMouseEvents = true.
        // Regular clicks pass through (hitTest returns nil).
        let dropTarget = NotchDropTargetWindow(notchFrame: initial.notchRect, screenFrame: screen.frame)
        dropTarget.onFilesDropped = { [weak self] urls in
            self?.appState.trayManager.addFiles(urls: urls)
            self?.appState.notchViewModel.open()
        }
        dropTarget.onDragEntered = { [weak self] in
            self?.appState.notchViewModel.hover()
        }
        dropTarget.onDragExited = { [weak self] in
            guard self?.appState.notchViewModel.state == .hovering else { return }
            self?.appState.notchViewModel.unhover()
        }
        dropTarget.orderFrontRegardless()
        self.dropTargetWindow = dropTarget

        // Reset auto-close on any nook interaction
        window.onUserInteraction = { [weak self] in
            self?.appState.notchViewModel.resetAutoClose()
        }

        // Start closed
        anim.applyState(.closed)

        setupGestures()
        startStatePolling()

        // Sync visibility with the CURRENT fullscreen/viewmodel state once.
        // Observation only fires on future changes -- without this, a rebuild
        // that happens mid-fullscreen shows windows that should be hidden (and
        // a rebuild while the nook is open starts visually closed).
        checkState()

        Logger.window.info("Setup complete")
    }

    // MARK: - Gesture Wiring

    private func setupGestures() {
        let gr = gestureRecognizer
        gr.hitRect = placement?.closedHitRect ?? .zero

        gr.onHoverEnter = { [weak self] in
            guard let self else { return }
            NotchSignposts.hoverEnter()
            if UserSettings.hoverToOpen {
                self.appState.notchViewModel.open()
            } else {
                self.appState.notchViewModel.hover()
            }
        }

        gr.onHoverExit = { [weak self] in
            self?.appState.notchViewModel.unhover()
        }

        gr.onPointerSample = { [weak self] location in
            self?.syncMousePassThrough(cursor: location)
        }

        gr.onTap = { [weak self] in
            guard let self else { return }
            NotchSignposts.tap()
            let vm = self.appState.notchViewModel
            switch vm.state {
            case .closed, .hovering: vm.open()
            default: break
            }
        }

        gr.onSwipe = { [weak self] direction in
            guard let self, UserSettings.allowGestures else { return }
            NotchSignposts.swipe()
            let vm = self.appState.notchViewModel
            switch direction {
            case .down where !vm.isLocked && (vm.state == .closed || vm.state == .hovering):
                vm.open()
            case .up where !vm.isLocked:
                vm.close()
            case .left, .right:
                self.handleMediaSwipe(direction: direction)
            default:
                break
            }
        }

        gr.start()
    }

    private func handleMediaSwipe(direction: GestureState.Direction) {
        guard UserSettings.swipeMediaControl else { return }
        let c = appState.nowPlayingController
        guard c.hasMedia else { return }
        let invert = UserSettings.invertMediaSwipe
        switch direction {
        case .right: invert ? c.previousTrack() : c.nextTrack()
        case .left: invert ? c.nextTrack() : c.previousTrack()
        default: break
        }
    }

    // MARK: - State Polling

    private var lastChangeCounter: Int = 0

    private func startStatePolling() {
        // Observation: react when ViewModel state, widget changes, or fullscreen flip.
        observationCancelled = false
        scheduleObservation()

        // UserDefaults: react when nook size, notch fine-tuning or the
        // activation zone change. Display choice is AppDelegate's job.
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: UserDefaults.standard,
            queue: .main
        ) { [weak self] _ in
            // Delivered on `.main`; assumeIsolated makes these @MainActor calls
            // compiler-checked without an async hop.
            MainActor.assumeIsolated { self?.refreshPlacement() }
        }
    }

    /// Re-arm observation tracking. `withObservationTracking` fires `onChange`
    /// exactly once per registration, so we re-register from inside the callback
    /// to keep listening.
    private func scheduleObservation() {
        guard !observationCancelled else { return }
        withObservationTracking {
            // Reads here are tracked. Touch every property whose change should
            // trigger checkState. The actual values are unused — the read is what counts.
            _ = appState.fullscreenMonitor.fullscreenDisplays
            _ = appState.notchViewModel.state
            _ = appState.widgetRegistry.changeCounter
        } onChange: { [weak self] in
            // onChange fires off the main actor. Hop back, then re-arm.
            DispatchQueue.main.async {
                guard let self else { return }
                self.checkState()
                self.scheduleObservation()
            }
        }
    }

    private func checkState() {
        // Hide in fullscreen (on this nook's own display) unless the user has opted in
        let inFullscreen = appState.fullscreenMonitor.isFullscreen(on: targetDisplayID)
        let showInFullscreen = UserDefaults.standard.bool(forKey: "showInFullscreen")
        let shouldHide = inFullscreen && !showInFullscreen

        if shouldHide {
            if notchWindow?.isVisible == true {
                notchWindow?.orderOut(nil)
                dropTargetWindow?.orderOut(nil)
            }
            return
        } else if notchWindow?.isVisible == false {
            notchWindow?.orderFrontRegardless()
            dropTargetWindow?.orderFrontRegardless()
            // Force re-apply animation state — the ViewModel may have changed while hidden
            let current = appState.notchViewModel.state
            lastAnimatedState = current
            animator?.applyState(current)
            updateActiveContentRect(for: current)
        }

        // Re-update content rect if widget visibility changed
        let cc = appState.widgetRegistry.changeCounter
        if cc != lastChangeCounter {
            lastChangeCounter = cc
            let s = appState.notchViewModel.state
            if s == .open || s == .expanded {
                updateActiveContentRect(for: s)
            }
        }

        let current = appState.notchViewModel.state
        guard current != lastAnimatedState else { return }
        lastAnimatedState = current

        NotchSignposts.signposter.withIntervalSignpost("Window State") {
            animator?.applyState(current)
            updateActiveContentRect(for: current)
            applyHitRect(for: current)
        }
        if current == .closed {
            gestureRecognizer.setHoveringState(false)
        }
    }

    /// Let clicks beside the visible nook fall through to whatever is below.
    private func syncMousePassThrough(cursor: NSPoint = NSEvent.mouseLocation) {
        notchWindow?.updateMousePassThrough(cursor: cursor, state: appState.notchViewModel.state)
    }

    /// Point the gesture recognizer at the hit rect for `state`.
    private func applyHitRect(for state: NotchViewModel.State) {
        guard let placement else { return }
        switch state {
        case .open, .expanded:
            gestureRecognizer.hitRect = placement.openHitRect
            gestureRecognizer.isNookActive = true
        case .closed, .hovering:
            gestureRecognizer.hitRect = placement.closedHitRect
            gestureRecognizer.isNookActive = false
        }
    }

    /// Re-place the window if a size, fine-tuning or zone setting changed.
    private func refreshPlacement() {
        guard let screen = currentScreen else { return }
        let next = makePlacement(on: screen)
        guard next != placement else { return }
        apply(next, screenFrame: screen.frame)
        Logger.window.info("Nook re-placed after settings change")
    }

    // MARK: - Content Rect

    /// Sets the window's activeContentRect so clicks outside the visible
    /// nook shape pass through to apps behind.
    private func updateActiveContentRect(for state: NotchViewModel.State) {
        guard let window = notchWindow else { return }

        switch state {
        case .closed, .hovering:
            // Small rect over the notch shape so clicks are caught by the window.
            // Convert from screen coordinates to window coordinates.
            let windowFrame = window.frame
            let notch = adjustedNotchSize
            let padding: CGFloat = state == .hovering ? 20 : 10
            window.activeContentRect = NSRect(
                x: (windowFrame.width - notch.width) / 2 - padding,
                y: windowFrame.height - notch.height - padding,
                width: notch.width + padding * 2,
                height: notch.height + padding
            )
        case .open, .expanded:
            let windowSize = window.frame.size
            let shrinkToFit = UserDefaults.standard.object(forKey: "nookShrinkToFit") != nil
                ? UserDefaults.standard.bool(forKey: "nookShrinkToFit") : true
            let ideal = idealNookWidth()
            let contentWidth: CGFloat
            if shrinkToFit {
                contentWidth = min(windowSize.width, ideal)
            } else {
                let configured = UserDefaults.standard.double(forKey: "nookWidth")
                contentWidth = min(windowSize.width, max(ideal, CGFloat(configured > 0 ? configured : 600)))
            }
            window.activeContentRect = NSRect(
                x: (windowSize.width - contentWidth) / 2,
                y: 0,
                width: contentWidth,
                height: windowSize.height
            )
        }
        // The rect (or the state, via the animator) just changed: re-decide
        // pass-through now rather than on the next mouse event.
        syncMousePassThrough()
    }

    /// Width the nook needs based on visible widgets — the same
    /// `WidgetRegistry.idealNookWidth` NotchView draws with.
    private func idealNookWidth() -> CGFloat {
        let hideMedia = UserDefaults.standard.object(forKey: "hideMediaWhenIdle") != nil
            ? UserDefaults.standard.bool(forKey: "hideMediaWhenIdle") : true
        let ws = UserDefaults.standard.object(forKey: "widgetSpacing") != nil
            ? UserDefaults.standard.double(forKey: "widgetSpacing") : 8
        let np = UserDefaults.standard.object(forKey: "nookPadding") != nil
            ? UserDefaults.standard.double(forKey: "nookPadding") : 10
        return appState.widgetRegistry.idealNookWidth(
            minWidth: adjustedNotchSize.width + 80,
            hidingMedia: hideMedia && !appState.nowPlayingController.hasMedia,
            spacing: CGFloat(ws),
            padding: CGFloat(np)
        )
    }

    // MARK: - Placement

    private var currentScreen: NSScreen? {
        NSScreen.screens.first { $0.displayID == targetDisplayID }
    }

    /// This display's notch size corrected by the user's fine-tuning sliders.
    private var adjustedNotchSize: CGSize {
        let geo = screenContext.geometry
        return CGSize(
            width: geo.width + CGFloat(UserDefaults.standard.double(forKey: "notchWidthAdjust")),
            height: geo.height + CGFloat(UserDefaults.standard.double(forKey: "notchHeightAdjust"))
        )
    }

    private var nookSize: CGSize {
        CGSize(
            width: UserDefaults.standard.double(forKey: "nookWidth").nonZero ?? Double(WindowConstants.nookWidth),
            height: UserDefaults.standard.double(forKey: "nookHeight").nonZero ?? Double(WindowConstants.nookHeight)
        )
    }

    /// User-configurable horizontal padding around the notch that forms the
    /// hover/activation zone. Larger = the nook reacts before the cursor reaches
    /// the notch (more sensitive). Falls back to the default when unset.
    private var activationZonePadding: CGFloat {
        UserDefaults.standard.object(forKey: "activationZonePadding") != nil
            ? CGFloat(UserDefaults.standard.double(forKey: "activationZonePadding"))
            : WindowConstants.defaultActivationZonePadding
    }

    private func makePlacement(on screen: NSScreen) -> NookPlacement {
        NookPlacement(
            screenFrame: screen.frame,
            notchSize: adjustedNotchSize,
            nookSize: nookSize,
            activationPadding: activationZonePadding
        )
    }

    /// Move both windows and the hit rects to `next`.
    private func apply(_ next: NookPlacement, screenFrame: NSRect) {
        placement = next
        notchWindow?.setFrame(next.windowFrame, display: true)
        dropTargetWindow?.updateFrame(next.notchRect, screenFrame: screenFrame)
        let state = appState.notchViewModel.state
        updateActiveContentRect(for: state)
        applyHitRect(for: state)
    }

    /// Move this nook to `screen` (possibly a different display) with fresh
    /// geometry, reusing the existing windows. Used for display reconfiguration,
    /// wake, and preferred-display changes.
    func relocate(to screen: NSScreen, geometry: NotchGeometry) {
        guard notchWindow != nil else { return }
        let moved = screen.displayID != targetDisplayID
        targetDisplayID = screen.displayID
        screenContext.geometry = geometry
        let next = makePlacement(on: screen)
        let changed = moved || next != placement
        apply(next, screenFrame: screen.frame)
        // A real move can leave the window server's level/ordering stale, so
        // re-apply state. Skip when nothing changed: for .open that would call
        // makeKeyAndOrderFront and steal focus on every wake. Skip while hidden
        // for fullscreen too, or .open would order it front.
        if changed, notchWindow?.isVisible == true {
            animator?.applyState(appState.notchViewModel.state)
            dropTargetWindow?.orderFrontRegardless()
            syncMousePassThrough()
        }
        checkState()
        if moved {
            Logger.window.info("Nook moved to \(screen.displayName)")
        }
    }

    /// Stop the gesture recognizer for this controller (sleep). Pair with `resume()`.
    func suspend() {
        gestureRecognizer.stop()
    }

    /// Restart the gesture recognizer after wake.
    func resume() {
        gestureRecognizer.start()
    }

    /// Remove windows and stop observation. Used when a screen disconnects or mirror mode changes.
    func teardown() {
        observationCancelled = true
        if let defaultsObserver {
            NotificationCenter.default.removeObserver(defaultsObserver)
        }
        defaultsObserver = nil
        gestureRecognizer.stop()
        notchWindow?.close()
        dropTargetWindow?.close()
        notchWindow = nil
        dropTargetWindow = nil
    }
}
