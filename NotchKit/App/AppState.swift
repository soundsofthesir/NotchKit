import AppKit
import Foundation
import SwiftData
import Observation
import os

/// Root application state. Owns all subsystems and is injected into the SwiftUI
/// environment. Each widget and view pulls only the dependencies it needs.
@MainActor
@Observable
final class AppState {

    // MARK: - Core Subsystems

    let notchViewModel = NotchViewModel()
    let widgetRegistry = WidgetRegistry()
    let fullscreenMonitor = FullscreenMonitor()
    let pluginManager = PluginManager()

    // MARK: - Widget Managers

    let nowPlayingController = NowPlayingController()
    let calendarManager = CalendarManager()
    let clipboardManager = ClipboardManager()
    let quickAppsManager = QuickAppsManager()
    let notesManager = NotesManager()
    let pomodoroManager = PomodoroManager()
    let trayManager = TrayManager()
    let shortcutsManager = ShortcutsManager()
    let cameraManager = CameraManager()
    let weatherManager = WeatherManager()
    let systemStatsManager = SystemStatsManager()
    let quickTogglesManager = QuickTogglesManager()
    let toolboxManager = ToolboxManager()
    let hotspotManager = HotspotManager()
    let tmuxManager = TmuxManager()
    let dockerManager = DockerManager()
    let sshManager = SSHManager()
    let portManager = PortManager()
    let gitManager = GitManager()
    let homebrewManager = HomebrewManager()
    let processTopManager = ProcessTopManager()
    let k8sManager = K8sManager()
    let backgroundJobsManager = BackgroundJobsManager()
    let cronManager = CronManager()
    let networkDebugManager = NetworkDebugManager()
    let worldClockManager = WorldClockManager()
    let batteryManager = BatteryManager()
    let audioSwitcherManager = AudioSwitcherManager()
    let countdownManager = CountdownManager()
    let colorPickerManager = ColorPickerManager()
    let currencyManager = CurrencyManager()
    let stocksManager = StocksManager()
    let habitManager = HabitManager()
    let focusManager = FocusManager()
    let remoteDesktopManager = RemoteDesktopManager()
    let protonVPNManager = ProtonVPNManager()
    let netMonitorManager = NetMonitorManager()
    let usbCCableManager = USBCCableManager()
    let claudeUsageManager = ClaudeUsageManager()

    // MARK: - Notch Label

    /// Drives the floating value beside the notch. Depends on the stats and
    /// power managers rather than sampling itself -- see NotchLabelManager.
    ///
    /// Lazy because it needs two siblings that are only available once the
    /// default-value properties are initialized. `@ObservationIgnored` because
    /// the reference itself never changes -- views observe the manager, which is
    /// `@Observable` in its own right -- and the Observation macro cannot wrap a
    /// `lazy` stored property.
    @ObservationIgnored
    private(set) lazy var notchLabelManager = NotchLabelManager(
        stats: systemStatsManager,
        power: powerMonitor
    )

    // MARK: - System Monitors

    let volumeController = VolumeController()
    let lidDisplayController = LidDisplayController()
    let mediaKeyTap = MediaKeyTap()
    let quickPeekManager = QuickPeekManager()
    let powerMonitor = PowerMonitor()
    let bluetoothMonitor = BluetoothMonitor()
    let wallpaperReader = WallpaperReader()
    let networkMonitor = NetworkMonitor()
    let hotkeyManager = HotkeyManager()
    let scrollSyncManager = ScrollSyncManager()

    // MARK: - Live Activities

    private var _liveActivityManager: LiveActivityManager?
    var liveActivityManager: LiveActivityManager {
        if let existing = _liveActivityManager { return existing }
        let manager = LiveActivityManager(registry: widgetRegistry)
        _liveActivityManager = manager
        return manager
    }

    // MARK: - Persistence

    let modelContainer: ModelContainer

    // MARK: - Display State

    var isNotchAvailable: Bool = false
    var notchGeometry: NotchGeometry = .default

    // MARK: - Init

    init() {
        self.modelContainer = ModelContainerSetup.create()
    }

    // MARK: - Bootstrap

    func bootstrap() {
        // 1. Detect notch (after carrying hand-tuned widths over to measured ones)
        NotchMeasurement.migrateLegacyWidthAdjustIfNeeded()
        let detector = NotchDetector()
        if let geometry = detector.detect() {
            isNotchAvailable = true
            notchGeometry = geometry
            Logger.app.info("Notch available: \(geometry.width)x\(geometry.height)")
        } else {
            Logger.app.info("No notch detected")
        }

        // 2. Register all built-in widgets (metadata from WidgetMetadata.builtIn)
        registerBuiltIn(MediaPlayerWidget(controller: nowPlayingController))
        registerBuiltIn(CalendarWidget(manager: calendarManager))
        registerBuiltIn(ClipboardHistoryWidget(manager: clipboardManager, modelContainer: modelContainer))
        registerBuiltIn(QuickAppsWidget(manager: quickAppsManager))
        registerBuiltIn(NotesWidget(manager: notesManager, modelContainer: modelContainer))
        registerBuiltIn(PomodoroWidget(manager: pomodoroManager))
        registerBuiltIn(TodoWidget(modelContainer: modelContainer))
        registerBuiltIn(FileTrayWidget(manager: trayManager))
        registerBuiltIn(ShortcutsWidget(manager: shortcutsManager))
        registerBuiltIn(MirrorWidget(camera: cameraManager))
        registerBuiltIn(WeatherWidget(manager: weatherManager))
        registerBuiltIn(SystemStatsWidget(manager: systemStatsManager))
        registerBuiltIn(QuickTogglesWidget(manager: quickTogglesManager))
        registerBuiltIn(ProxyToolsWidget(manager: toolboxManager))
        registerBuiltIn(TailscaleWidget(manager: toolboxManager))
        registerBuiltIn(HotspotWidget(manager: hotspotManager))
        registerBuiltIn(TmuxSessionsWidget(manager: tmuxManager))
        // Developer tools
        registerBuiltIn(DockerWidget(manager: dockerManager))
        registerBuiltIn(SSHConnectWidget(manager: sshManager))
        registerBuiltIn(PortMonitorWidget(manager: portManager))
        registerBuiltIn(GitStatusWidget(manager: gitManager))
        registerBuiltIn(HomebrewWidget(manager: homebrewManager))
        registerBuiltIn(ProcessTopWidget(manager: processTopManager))
        registerBuiltIn(KubernetesPodsWidget(manager: k8sManager))
        registerBuiltIn(BackgroundJobsWidget(manager: backgroundJobsManager))
        registerBuiltIn(CronViewerWidget(manager: cronManager))
        registerBuiltIn(NetworkDebugWidget(manager: networkDebugManager))
        // General widgets
        registerBuiltIn(WorldClockWidget(manager: worldClockManager))
        registerBuiltIn(BatteryDetailsWidget(manager: batteryManager))
        registerBuiltIn(AudioSwitcherWidget(manager: audioSwitcherManager))
        registerBuiltIn(CountdownWidget(manager: countdownManager))
        registerBuiltIn(ColorPickerWidget(manager: colorPickerManager))
        registerBuiltIn(BluetoothDevicesWidget(monitor: bluetoothMonitor))
        registerBuiltIn(CurrencyConverterWidget(manager: currencyManager))
        registerBuiltIn(StocksTickerWidget(manager: stocksManager))
        registerBuiltIn(HabitTrackerWidget(manager: habitManager))
        registerBuiltIn(FocusModeWidget(manager: focusManager))
        registerBuiltIn(RemoteDesktopWidget(manager: remoteDesktopManager))
        registerBuiltIn(ProtonVPNWidget(manager: protonVPNManager))
        registerBuiltIn(NetMonitorWidget(manager: netMonitorManager))
        registerBuiltIn(USBCCableWidget(manager: usbCCableManager))
        registerBuiltIn(ClaudeUsageWidget(manager: claudeUsageManager))

        // The usage manager feeds both the nook widget and the notch line, and
        // the line can be enabled while the widget is not — so AppState owns
        // its lifetime unconditionally. The steady-state cost is one
        // incremental read of new transcript bytes per minute.
        claudeUsageManager.start()

        // 3. Load third-party plugins
        pluginManager.loadAll()
        pluginManager.registerAll(into: widgetRegistry)

        // 4. Load enabled widget ordering and visibility
        widgetRegistry.loadPersistedOrder()
        widgetRegistry.loadPersistedHidden()

        // 5. Activate enabled widgets
        widgetRegistry.activateAll()

        // 6. Start system monitors
        fullscreenMonitor.start()
        volumeController.start()
        lidDisplayController.start()
        powerMonitor.start()
        networkMonitor.start()
        // Like the Claude usage line, the label can be enabled while its
        // source's widget is not, so AppState owns its lifetime. It costs one
        // slow timer, and nothing at all while disabled.
        notchLabelManager.start()
        liveActivityManager.refresh()

        // 7. Media key tap (safe: checks Accessibility before intercepting)
        mediaKeyTap.onPlayPause = { [weak self] in self?.nowPlayingController.togglePlayPause() }
        mediaKeyTap.onNext = { [weak self] in self?.nowPlayingController.nextTrack() }
        mediaKeyTap.onPrevious = { [weak self] in self?.nowPlayingController.previousTrack() }
        mediaKeyTap.start()

        // 8. Suspend polling during system sleep to save battery
        observeSleepWake()
    }

    // MARK: - Built-In Registration Helper

    /// Registers a built-in widget using its metadata from WidgetMetadata.builtIn.
    private func registerBuiltIn<W: NookWidget>(_ widget: W) {
        guard let meta = WidgetMetadata.builtIn[widget.identifier] else {
            Logger.app.warning("No built-in metadata for \(widget.identifier.rawValue)")
            return
        }
        widgetRegistry.register(widget, metadata: meta)
    }

    // MARK: - Sleep / Wake

    func observeSleepWake() {
        let ws = NSWorkspace.shared.notificationCenter
        // Both observers are delivered on `.main`, so the callbacks run on the
        // main thread; assumeIsolated makes the @MainActor suspend()/resume()
        // calls compiler-checked.
        ws.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.suspend() }
        }
        ws.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                MainActor.assumeIsolated { self?.resume() }
            }
        }
    }

    /// Hooks the AppDelegate (or other owner of window controllers) installs
    /// so we can route sleep/wake events to per-controller gesture recognizers.
    var onSuspend: (() -> Void)?
    var onResume: (() -> Void)?

    /// Guards against unbalanced sleep/wake notifications. Without it, a stray
    /// second `didWake` would call `activateAll()` twice — and a few managers'
    /// `start()` overwrite their timer without invalidating the old one, leaking
    /// a timer that fires forever. This keeps suspend/resume strictly idempotent.
    private var isSuspended = false

    private func suspend() {
        guard !isSuspended else { return }
        isSuspended = true
        onSuspend?()
        powerMonitor.stop()
        networkMonitor.stop()
        notchLabelManager.suspend()
        // Pause every widget's refresh timer. Many managers shell out (git,
        // docker, kubectl, networksetup) or hit the network on each tick; without
        // this, the instant the machine wakes they all fire at once — a needless
        // CPU/battery burst. `activateAll()` on resume restarts them, reusing the
        // exact lifecycle already run at launch.
        widgetRegistry.deactivateAll()
        Logger.app.info("Suspended polling for sleep")
    }

    private func resume() {
        guard isSuspended else { return }
        isSuspended = false
        onResume?()
        powerMonitor.start()
        networkMonitor.start()
        notchLabelManager.resume()
        widgetRegistry.activateAll()
        Logger.app.info("Resumed polling after wake")
    }

    // MARK: - Shutdown

    func shutdown() {
        widgetRegistry.deactivateAll()
        notchLabelManager.stop()
        onSuspend?()
        fullscreenMonitor.stop()
        volumeController.stop()
        lidDisplayController.stop()
        mediaKeyTap.stop()
        powerMonitor.stop()
        networkMonitor.stop()
        Logger.app.info("AppState shutdown complete")
    }
}
