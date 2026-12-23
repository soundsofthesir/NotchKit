import AppKit
import SwiftUI
import os

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem!
    private var windowControllers: [NotchWindowController] = []
    private var settingsController: SettingsWindowController?
    private var onboardingController: OnboardingWindowController?
    private var urlSchemeHandler: URLSchemeHandler?
    private var appState: AppState?
    private var nookReconcileDebouncer: DispatchWorkItem?
    private var displayPreferences = DisplayPreferences.current
    private var defaultsObserver: NSObjectProtocol?

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        Logger.app.info("NotchKit launching")

        let state = AppState()
        self.appState = state
        state.bootstrap()

        // Route sleep/wake to per-controller gesture recognizers.
        state.onSuspend = { [weak self] in
            self?.windowControllers.forEach { $0.suspend() }
        }
        state.onResume = { [weak self] in
            self?.windowControllers.forEach { $0.resume() }
        }

        setupStatusItem()

        reconcileNookWindows(state: state)

        settingsController = SettingsWindowController(appState: state)

        let urlHandler = URLSchemeHandler(appState: state)
        urlHandler.setup()
        self.urlSchemeHandler = urlHandler

        // Listen for notifications from settings / URL scheme / App Intents
        NotificationCenter.default.addObserver(self, selector: #selector(openSettings), name: .openSettings, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(openNook), name: .notchKitOpenNook, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(closeNook), name: .notchKitCloseNook, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(togglePlayPause), name: .notchKitPlayPause, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(nextTrackAction), name: .notchKitNextTrack, object: nil)

        // Mirror mode, preferred display and simulated-notch toggles decide which
        // displays get a nook.
        // Posted on the writer's thread, so pin delivery to main.
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: UserDefaults.standard,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.defaultsChanged() }
        }

        // Top-level recovery for screen reconfig and wake — survives per-controller teardown.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(systemDidWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        state.hotkeyManager.start { [weak self] in
            self?.toggleNook()
        }

        // Show onboarding on first launch
        let onboarding = OnboardingWindowController()
        self.onboardingController = onboarding
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            onboarding.showIfNeeded()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        nookReconcileDebouncer?.cancel()
        if let defaultsObserver {
            NotificationCenter.default.removeObserver(defaultsObserver)
        }
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        appState?.hotkeyManager.stop()
        windowControllers.forEach { $0.teardown() }
        appState?.shutdown()
        Logger.app.info("NotchKit shutting down")
    }

    // MARK: - Status Bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            // Use a reliable SF Symbol -- "rectangle.topthird.inset.filled" may not exist on all OS versions
            let image = NSImage(systemSymbolName: "menubar.rectangle", accessibilityDescription: "NotchKit")
                ?? NSImage(systemSymbolName: "rectangle.split.3x1", accessibilityDescription: "NotchKit")
                ?? NSImage(systemSymbolName: "square.split.2x1", accessibilityDescription: "NotchKit")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "NotchKit"
        }

        let menu = NSMenu()

        let openItem = NSMenuItem(title: "Open Nook", action: #selector(openNook), keyEquivalent: "o")
        openItem.target = self
        menu.addItem(openItem)

        let closeItem = NSMenuItem(title: "Close Nook", action: #selector(closeNook), keyEquivalent: "w")
        closeItem.target = self
        menu.addItem(closeItem)

        let lockItem = NSMenuItem(title: "Toggle Lock", action: #selector(toggleLock), keyEquivalent: "l")
        lockItem.target = self
        menu.addItem(lockItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit NotchKit", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func toggleNook() {
        guard let vm = appState?.notchViewModel else { return }
        appState?.fullscreenMonitor.recheck()
        switch vm.state {
        case .closed, .hovering:
            vm.open()
        case .open, .expanded:
            vm.close()
        }
    }

    // MARK: - Actions

    @objc private func openNook() {
        // Explicit user intent: refresh the fullscreen flag first so a stale
        // `true` (lost exit event across sleep/wake) can't swallow the open.
        appState?.fullscreenMonitor.recheck()
        appState?.notchViewModel.open()
    }

    @objc private func closeNook() {
        appState?.notchViewModel.close()
    }

    @objc private func toggleLock() {
        appState?.notchViewModel.toggleLock()
    }

    @objc private func openSettings() {
        // Close the nook so it doesn't cover the settings window
        appState?.notchViewModel.close()
        settingsController?.show()
    }

    @objc private func togglePlayPause() {
        appState?.nowPlayingController.togglePlayPause()
    }

    @objc private func nextTrackAction() {
        appState?.nowPlayingController.nextTrack()
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }

    // MARK: - Nook Window Management

    /// The settings that decide which displays get a nook.
    private struct DisplayPreferences: Equatable {
        let mirror: Bool
        let preferredDisplayID: Int
        let allowNonNotch: Bool

        static var current: DisplayPreferences {
            let defaults = UserDefaults.standard
            return DisplayPreferences(
                mirror: defaults.bool(forKey: "mirrorToAllDisplays"),
                preferredDisplayID: defaults.integer(forKey: "preferredDisplayID"),
                allowNonNotch: defaults.bool(forKey: "enableOnNonNotchScreens")
            )
        }
    }

    /// Bring the nook windows in line with the current displays and settings.
    /// Existing windows are kept or moved; only windows whose display is gone
    /// (with nowhere to move) are destroyed. See `NookDisplayPlan`.
    private func reconcileNookWindows(state: AppState) {
        // Read settings fresh: a wake or screen event must not act on a cache.
        displayPreferences = .current
        let detector = NotchDetector()
        let screens = NSScreen.screens
        let detected = Dictionary(
            screens.compactMap { screen in detector.detect(on: screen).map { (screen.displayID, (screen, $0)) } },
            uniquingKeysWith: { first, _ in first }
        )

        let preferredID = NSScreen.preferred?.displayID
        let desired = NookDisplayPlan.targets(
            mirror: displayPreferences.mirror,
            candidates: screens.map { .init(id: $0.displayID, isEligible: detected[$0.displayID] != nil) },
            preferredID: preferredID
        )
        let diff = NookDisplayPlan.diff(current: windowControllers.map(\.targetDisplayID), desired: desired)

        let removed = windowControllers.filter { diff.remove.contains($0.targetDisplayID) }
        removed.forEach { $0.teardown() }
        windowControllers.removeAll { controller in removed.contains { $0 === controller } }

        for id in diff.keep {
            guard let (screen, geometry) = detected[id] else { continue }
            controller(on: id)?.relocate(to: screen, geometry: geometry)
        }
        for move in diff.moves {
            guard let (screen, geometry) = detected[move.to] else { continue }
            controller(on: move.from)?.relocate(to: screen, geometry: geometry)
        }
        for id in diff.add {
            guard let (screen, geometry) = detected[id] else { continue }
            let controller = NotchWindowController(appState: state)
            controller.setup(on: screen, geometry: geometry)
            windowControllers.append(controller)
        }

        if desired.isEmpty {
            Logger.app.warning("No eligible display for the nook")
        } else if !diff.moves.isEmpty || !diff.remove.isEmpty || !diff.add.isEmpty {
            Logger.app.info("Nook windows: kept \(diff.keep.count), moved \(diff.moves.count), removed \(diff.remove.count), added \(diff.add.count)")
        }
    }

    private func controller(on displayID: CGDirectDisplayID) -> NotchWindowController? {
        windowControllers.first { $0.targetDisplayID == displayID }
    }

    private func defaultsChanged() {
        let current = DisplayPreferences.current
        guard current != displayPreferences else { return }
        displayPreferences = current
        Logger.app.info("Display preferences changed (mirror: \(current.mirror))")
        scheduleNookReconcile(after: 0)
    }

    // MARK: - Screen / Wake Recovery

    @objc private func screenParametersChanged() {
        Logger.app.info("Screen parameters changed (app-level)")
        scheduleNookReconcile(after: 0.4)
    }

    @objc private func systemDidWake() {
        Logger.app.info("System did wake — scheduling nook reconcile")
        scheduleNookReconcile(after: 1.0)
    }

    /// Coalesces bursts of screen-reconfig events into a single reconcile.
    private func scheduleNookReconcile(after delay: TimeInterval) {
        nookReconcileDebouncer?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let state = self.appState else { return }
            // Screens just changed -- the fullscreen flag may be stale.
            state.fullscreenMonitor.recheck()
            self.reconcileNookWindows(state: state)
        }
        nookReconcileDebouncer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // MARK: - Plugin File Handler

    /// Called when a .nookwidget file/folder is opened (double-clicked in Finder).
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard url.pathExtension == "nookwidget" else { continue }
            Logger.app.info("Opening plugin file: \(url.lastPathComponent)")
            installPluginWithConfirmation(from: url)
        }
    }

    private func installPluginWithConfirmation(from url: URL) {
        guard let state = appState else { return }

        // Read manifest for display info
        let manifestURL = url.appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: manifestURL),
              let manifest = try? JSONDecoder().decode(PluginLoader.PluginManifest.self, from: data) else {
            showAlert(
                title: "Invalid Widget",
                message: "The file \"\(url.lastPathComponent)\" does not contain a valid widget manifest."
            )
            return
        }

        let alert = NSAlert()
        alert.messageText = "Install Widget?"
        alert.informativeText = "\"\(manifest.name)\" by \(manifest.author)\n\(manifest.description ?? "")\n\nThis widget will be added to your nook."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Install")
        alert.addButton(withTitle: "Cancel")

        if alert.runModal() == .alertFirstButtonReturn {
            state.pluginManager.install(from: url)
            // Re-register so it's immediately available
            state.pluginManager.registerAll(into: state.widgetRegistry)
            showAlert(
                title: "Widget Installed",
                message: "\"\(manifest.name)\" has been installed. Enable it in Settings → Widgets."
            )
        }
    }

    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
