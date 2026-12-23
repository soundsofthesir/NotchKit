import AppKit
import Observation
import os

/// Tracks which displays are showing a native fullscreen Space, so each nook
/// can hide on its own display without affecting mirrors on the others.
///
/// Primary signal: the window server's current Space (`FullscreenSpaceQuery`), which
/// is recomputed from scratch on every check and so can't go stale. Fallback,
/// if the private call is unavailable: a window-list heuristic for the
/// preferred screen only.
@MainActor
@Observable
final class FullscreenMonitor {

    private(set) var fullscreenDisplays: Set<CGDirectDisplayID> = []

    /// Any display is fullscreen. Drives the revalidation timer.
    var isFullscreen: Bool { !fullscreenDisplays.isEmpty }

    func isFullscreen(on displayID: CGDirectDisplayID) -> Bool {
        fullscreenDisplays.contains(displayID)
    }

    private var observers: [NSObjectProtocol] = []
    private var workspaceObservers: [NSObjectProtocol] = []
    private var revalidationTimer: Timer?

    func start() {
        // Monitor active space changes -- fullscreen apps get their own Space.
        // NOTE: the NSWindow fullscreen notifications only fire for THIS
        // process's windows; other apps' transitions are invisible here. The
        // cross-app signals are the workspace notifications below, and they can
        // be dropped across sleep/wake -- hence the revalidation timer.
        let enterObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didEnterFullScreenNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkFullscreen() }
        }

        let exitObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didExitFullScreenNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkFullscreen() }
        }

        // Also monitor active Space changes
        let spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkFullscreen() }
        }

        // App switches change which window is frontmost-fullscreen
        let activateObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkFullscreen() }
        }

        // Wake can consume a fullscreen-exit without any Space notification
        let wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkFullscreen() }
        }

        observers = [enterObserver, exitObserver]
        workspaceObservers = [spaceObserver, activateObserver, wakeObserver]

        // Self-heal: a stale `true` hides the nook indefinitely (the exit event
        // can be lost across clamshell sleep). While the flag is raised,
        // revalidate periodically so it can never get stuck. Costs nothing in
        // the common (not-fullscreen) case.
        revalidationTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isFullscreen else { return }
                self.checkFullscreen()
            }
        }

        // Initial check
        checkFullscreen()

        Logger.app.info("FullscreenMonitor started")
    }

    /// Force an immediate re-check. Called before honoring explicit user
    /// intent (menu / hotkey open) so a stale flag can't swallow the action.
    func recheck() {
        checkFullscreen()
    }

    func stop() {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        for observer in workspaceObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        observers.removeAll()
        workspaceObservers.removeAll()
        revalidationTimer?.invalidate()
        revalidationTimer = nil
    }

    private func checkFullscreen() {
        let next: Set<CGDirectDisplayID>
        let separateSpaces = NSScreen.screensHaveSeparateSpaces
        // No answer from the window server: the heuristic is better than
        // assuming "never fullscreen".
        if let displays = FullscreenSpaceQuery.live?.fullscreenDisplays(
            among: NSScreen.screens.map(\.displayID),
            separateSpaces: separateSpaces
        ) {
            next = displays
        } else {
            next = heuristicFullscreenDisplays()
        }

        if next != fullscreenDisplays {
            fullscreenDisplays = next
            // Default (notice) level so transitions survive in the unified log --
            // debug/info are memory-only and vanish, which made the stuck-flag
            // failure of Aug 2026 undiagnosable from `log show`.
            Logger.app.log("Fullscreen displays: \(next.sorted())")
        }
    }

    /// Fallback when the window server gives no answer: does the frontmost app
    /// have a window covering the preferred screen?
    private func heuristicFullscreenDisplays() -> Set<CGDirectDisplayID> {
        guard let frontmostApp = NSWorkspace.shared.frontmostApplication,
              let nookScreen = NSScreen.preferred else {
            return []
        }

        let pid = frontmostApp.processIdentifier
        let screenFrame = nookScreen.frame
        let windowList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []

        let hasFullscreenWindow = windowList.contains { info in
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID == pid,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let bounds = info[kCGWindowBounds as String] as? [String: Any],
                  let x = bounds["X"] as? CGFloat,
                  let y = bounds["Y"] as? CGFloat,
                  let width = bounds["Width"] as? CGFloat,
                  let height = bounds["Height"] as? CGFloat else {
                return false
            }

            // CGWindow uses top-left origin; convert screen frame to match
            let screenTop = NSScreen.screens.map(\.frame).reduce(CGRect.null, { $0.union($1) }).maxY
            let screenOriginY = screenTop - screenFrame.maxY

            // Check if window covers the nook's screen (not just any screen)
            let coversWidth = width >= screenFrame.width
            let coversHeight = height >= screenFrame.height
            let onSameScreen = abs(x - screenFrame.origin.x) < 10 && abs(y - screenOriginY) < 10

            return coversWidth && coversHeight && onSameScreen
        }

        return hasFullscreenWindow ? [nookScreen.displayID] : []
    }
}
