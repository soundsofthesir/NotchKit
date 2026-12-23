import AppKit
import os

/// Handles `notchkit://` URL scheme for external automation.
///
/// Supported URLs:
///   notchkit://open        -- Open the nook
///   notchkit://close       -- Close the nook
///   notchkit://toggle      -- Toggle open/closed
///   notchkit://play        -- Play media
///   notchkit://pause       -- Pause media
///   notchkit://next        -- Next track
///   notchkit://previous    -- Previous track
///   notchkit://settings    -- Open settings
final class URLSchemeHandler {

    private weak var appState: AppState?

    init(appState: AppState) {
        self.appState = appState
    }

    func setup() {
        // Register for Apple Events (URL handling)
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleURLEvent(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
        Logger.app.info("URL scheme handler registered")
    }

    @objc private func handleURLEvent(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        guard let urlString = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue,
              let url = URL(string: urlString),
              url.scheme == "notchkit" else {
            return
        }

        let command = url.host ?? ""
        Logger.app.info("URL command: \(command)")

        guard let state = appState else { return }

        DispatchQueue.main.async {
            switch command {
            case "open":
                state.notchViewModel.open()
            case "close":
                state.notchViewModel.close()
            case "toggle":
                if state.notchViewModel.shouldShowNook {
                    state.notchViewModel.close()
                } else {
                    state.notchViewModel.open()
                }
            case "play":
                state.nowPlayingController.play()
            case "pause":
                state.nowPlayingController.pause()
            case "next":
                state.nowPlayingController.nextTrack()
            case "previous":
                state.nowPlayingController.previousTrack()
            case "settings":
                // Handled by AppDelegate
                NotificationCenter.default.post(name: .openSettings, object: nil)
            case "install":
                self.handleInstall(url: url, appState: state)
            default:
                Logger.app.warning("Unknown URL command: \(command)")
            }
        }
    }

    // MARK: - Plugin Install via URL

    /// Handles `notchkit://install?url=https://example.com/Widget.nookwidget.zip`
    private func handleInstall(url: URL, appState: AppState) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let downloadURLString = components.queryItems?.first(where: { $0.name == "url" })?.value,
              let downloadURL = URL(string: downloadURLString) else {
            Logger.app.warning("Install command missing 'url' parameter")
            return
        }

        Logger.app.info("Installing plugin from URL: \(downloadURLString)")

        // Download to temp directory
        let task = URLSession.shared.downloadTask(with: downloadURL) { tempURL, response, error in
            DispatchQueue.main.async {
                if let error {
                    Logger.app.error("Plugin download failed: \(error.localizedDescription)")
                    return
                }
                guard let tempURL else { return }

                do {
                    let destDir = FileManager.default.temporaryDirectory
                        .appendingPathComponent(UUID().uuidString)
                    try FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)

                    let fileName = downloadURL.lastPathComponent
                    let destFile = destDir.appendingPathComponent(fileName)
                    try FileManager.default.moveItem(at: tempURL, to: destFile)

                    // If it's a zip, unzip it
                    if fileName.hasSuffix(".zip") {
                        let unzipDir = destDir.appendingPathComponent("unzipped")
                        try FileManager.default.createDirectory(at: unzipDir, withIntermediateDirectories: true)
                        let process = Process()
                        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
                        process.arguments = ["-o", destFile.path, "-d", unzipDir.path]
                        try process.run()
                        process.waitUntilExit()

                        // Find the .nookwidget bundle inside
                        if let contents = try? FileManager.default.contentsOfDirectory(at: unzipDir, includingPropertiesForKeys: nil),
                           let bundle = contents.first(where: { $0.pathExtension == "nookwidget" }) {
                            appState.pluginManager.install(from: bundle)
                            appState.pluginManager.registerAll(into: appState.widgetRegistry)
                        }
                    } else if fileName.hasSuffix(".nookwidget") {
                        appState.pluginManager.install(from: destFile)
                        appState.pluginManager.registerAll(into: appState.widgetRegistry)
                    }

                    // Cleanup
                    try? FileManager.default.removeItem(at: destDir)
                } catch {
                    Logger.app.error("Plugin install error: \(error.localizedDescription)")
                }
            }
        }
        task.resume()
    }
}

extension Notification.Name {
    static let openSettings = Notification.Name("NotchKit.openSettings")
}
