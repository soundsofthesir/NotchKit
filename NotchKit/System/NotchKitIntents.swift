import AppIntents

/// Open the NotchKit nook dashboard.
struct OpenNookIntent: AppIntent {
    static var title: LocalizedStringResource = "Open NotchKit Nook"
    static var description = IntentDescription("Opens the NotchKit nook dashboard.")

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NotificationCenter.default.post(name: .notchKitOpenNook, object: nil)
        }
        return .result()
    }
}

/// Close the NotchKit nook dashboard.
struct CloseNookIntent: AppIntent {
    static var title: LocalizedStringResource = "Close NotchKit Nook"
    static var description = IntentDescription("Closes the NotchKit nook dashboard.")

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NotificationCenter.default.post(name: .notchKitCloseNook, object: nil)
        }
        return .result()
    }
}

/// Toggle play/pause of the current media.
struct TogglePlayPauseIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Play/Pause"
    static var description = IntentDescription("Toggles media playback via NotchKit.")

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NotificationCenter.default.post(name: .notchKitPlayPause, object: nil)
        }
        return .result()
    }
}

/// Skip to the next track.
struct NextTrackIntent: AppIntent {
    static var title: LocalizedStringResource = "Next Track"
    static var description = IntentDescription("Skips to the next track via NotchKit.")

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NotificationCenter.default.post(name: .notchKitNextTrack, object: nil)
        }
        return .result()
    }
}

/// App Shortcuts provider -- makes intents discoverable in Spotlight and Siri.
struct NotchKitShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenNookIntent(),
            phrases: ["Open \(.applicationName)", "Show \(.applicationName) nook"],
            shortTitle: "Open Nook",
            systemImageName: "rectangle.topthird.inset.filled"
        )
        AppShortcut(
            intent: TogglePlayPauseIntent(),
            phrases: ["Play pause in \(.applicationName)"],
            shortTitle: "Play/Pause",
            systemImageName: "playpause"
        )
    }
}

// MARK: - Notification Names for Intent Actions

extension Notification.Name {
    static let notchKitOpenNook = Notification.Name("NotchKit.openNook")
    static let notchKitCloseNook = Notification.Name("NotchKit.closeNook")
    static let notchKitPlayPause = Notification.Name("NotchKit.playPause")
    static let notchKitNextTrack = Notification.Name("NotchKit.nextTrack")
}
