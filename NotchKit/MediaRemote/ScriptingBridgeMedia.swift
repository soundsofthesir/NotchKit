import AppKit
import ScriptingBridge
import os

/// Per-app media tracking via ScriptingBridge for Apple Music and Spotify.
/// Provides richer metadata than the universal MediaRemote approach.
enum MediaSource: String, CaseIterable {
    case universal = "Universal"
    case appleMusic = "Apple Music"
    case spotify = "Spotify"
}

/// Queries Apple Music or Spotify directly via ScriptingBridge/AppleScript.
final class ScriptingBridgeMediaController {

    struct TrackInfo {
        let title: String
        let artist: String
        let album: String
        let isPlaying: Bool
        let position: Double?
        let duration: Double?
    }

    private static let musicBundleID = "com.apple.Music"
    private static let spotifyBundleID = "com.spotify.client"

    // MARK: - Query

    func queryAppleMusic() -> TrackInfo? {
        guard isRunning(bundleID: Self.musicBundleID) else { return nil }
        return queryViaAppleScript(app: "Music")
    }

    func querySpotify() -> TrackInfo? {
        guard isRunning(bundleID: Self.spotifyBundleID) else { return nil }
        return queryViaAppleScript(app: "Spotify")
    }

    // MARK: - Commands

    func sendCommand(_ command: String, to app: String) {
        let source = "tell application \"\(app)\" to \(command)"
        runAppleScript(source)
    }

    func playPauseMusic() { sendCommand("playpause", to: "Music") }
    func nextTrackMusic() { sendCommand("next track", to: "Music") }
    func prevTrackMusic() { sendCommand("previous track", to: "Music") }

    func playPauseSpotify() { sendCommand("playpause", to: "Spotify") }
    func nextTrackSpotify() { sendCommand("next track", to: "Spotify") }
    func prevTrackSpotify() { sendCommand("previous track", to: "Spotify") }

    // MARK: - AppleScript Queries

    private func queryViaAppleScript(app: String) -> TrackInfo? {
        let source = """
        tell application "\(app)"
            if player state is playing then
                set trackName to name of current track
                set trackArtist to artist of current track
                set trackAlbum to album of current track
                set trackDuration to duration of current track
                set trackPosition to player position
                return trackName & "|||" & trackArtist & "|||" & trackAlbum & "|||" & trackDuration & "|||" & trackPosition & "|||playing"
            else if player state is paused then
                set trackName to name of current track
                set trackArtist to artist of current track
                set trackAlbum to album of current track
                return trackName & "|||" & trackArtist & "|||" & trackAlbum & "|||0|||0|||paused"
            else
                return "|||||||0|||0|||stopped"
            end if
        end tell
        """

        guard let result = runAppleScriptWithResult(source) else { return nil }
        let parts = result.components(separatedBy: "|||")
        guard parts.count >= 6 else { return nil }

        return TrackInfo(
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            isPlaying: parts[5] == "playing",
            position: Double(parts[4]),
            duration: Double(parts[3])
        )
    }

    // MARK: - Helpers

    private func isRunning(bundleID: String) -> Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first != nil
    }

    private func runAppleScript(_ source: String) {
        guard let script = NSAppleScript(source: source) else { return }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
        if let error {
            Logger.media.error("AppleScript error: \(error)")
        }
    }

    private func runAppleScriptWithResult(_ source: String) -> String? {
        guard let script = NSAppleScript(source: source) else { return nil }
        var error: NSDictionary?
        let result = script.executeAndReturnError(&error)
        if let error {
            Logger.media.debug("AppleScript query error: \(error)")
            return nil
        }
        return result.stringValue
    }
}
