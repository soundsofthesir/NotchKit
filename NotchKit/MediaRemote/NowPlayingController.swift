import AppKit
import Observation
import os

/// Observable controller that manages MediaRemote state.
///
/// Primary path: direct MediaRemote API via dlopen (works with Developer ID signed apps).
/// Fallback path: runs a small Swift script through Apple-signed /usr/bin/swift,
/// which bypasses the ad-hoc signing restriction on macOS Tahoe+.
@Observable
final class NowPlayingController {

    // MARK: - Published State

    var track: NowPlayingInfo?
    var isPlaying: Bool = false
    var artworkImage: NSImage?
    var hasMedia: Bool { track != nil }

    // MARK: - Internal

    private let bridge = MediaRemoteBridge()
    private let artworkCache = ArtworkCache()
    private var isStarted = false
    private var pollTimer: Timer?
    private var useHelperFallback = false
    private var helperScriptPath: String?
    private var helperProcess: Process?

    // MARK: - Lifecycle

    func start() {
        guard !isStarted else { return }

        do {
            try bridge.load()
        } catch {
            Logger.media.error("Failed to load MediaRemote: \(error.localizedDescription)")
            return
        }

        // Register for push notifications from MediaRemote
        bridge.registerForNotifications?(.main)

        NotificationCenter.default.addObserver(
            self, selector: #selector(infoDidChange),
            name: .mrNowPlayingInfoDidChange, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(playStateDidChange),
            name: .mrIsPlayingDidChange, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(infoDidChange),
            name: .mrNowPlayingAppDidChange, object: nil
        )

        // Fetch initial state via direct API
        fetchNowPlaying()
        fetchPlaybackState()

        // After a short delay, check if the direct API worked.
        // If not, switch to the helper fallback.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.checkAndStartPolling()
        }

        isStarted = true
        Logger.media.info("NowPlayingController started")
    }

    func stop() {
        guard isStarted else { return }
        pollTimer?.invalidate()
        pollTimer = nil
        helperProcess?.terminate()
        helperProcess = nil
        if let path = helperScriptPath { try? FileManager.default.removeItem(atPath: path) }
        bridge.unregisterForNotifications?()
        NotificationCenter.default.removeObserver(self)
        bridge.unload()
        isStarted = false
        Logger.media.info("NowPlayingController stopped")
    }

    // MARK: - Commands (always use the direct bridge — sendCommand works even when getInfo is blocked)

    func togglePlayPause() { _ = bridge.sendCommand?(MRCommand.togglePlayPause.rawValue, nil) }
    func nextTrack()       { _ = bridge.sendCommand?(MRCommand.nextTrack.rawValue, nil) }
    func previousTrack()   { _ = bridge.sendCommand?(MRCommand.previousTrack.rawValue, nil) }
    func play()            { _ = bridge.sendCommand?(MRCommand.play.rawValue, nil) }
    func pause()           { _ = bridge.sendCommand?(MRCommand.pause.rawValue, nil) }

    // MARK: - Polling Setup

    private func checkAndStartPolling() {
        if track == nil {
            // Direct API returned nothing — switch to helper fallback
            useHelperFallback = true
            prepareHelperScript()
            Logger.media.info("Direct MediaRemote blocked — using /usr/bin/swift helper fallback")
            fetchViaHelper()
        } else {
            Logger.media.info("Direct MediaRemote OK")
        }

        pollTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.useHelperFallback {
                self.fetchViaHelper()
            } else {
                self.fetchNowPlaying()
                self.fetchPlaybackState()
            }
        }
    }

    // MARK: - Direct API Fetch

    private func fetchNowPlaying() {
        bridge.getNowPlayingInfo?(.main) { [weak self] dict in
            guard let self else { return }

            guard let rawDict = dict as? [String: Any], !rawDict.isEmpty else {
                if self.track != nil {
                    self.track = nil
                    self.artworkImage = nil
                }
                return
            }

            let info = NowPlayingInfo(dictionary: rawDict)
            if info.title != self.track?.title || info.artist != self.track?.artist {
                Logger.media.info("Now playing: \(info.title) — \(info.artist)")
            }
            self.track = info

            if let data = rawDict[MRInfoKey.artworkData] as? Data {
                self.artworkImage = self.artworkCache.image(for: data)
            } else {
                self.artworkImage = nil
            }
        }
    }

    private func fetchPlaybackState() {
        bridge.getIsPlaying?(.main) { [weak self] playing in
            self?.isPlaying = playing
        }
    }

    // MARK: - Helper Fallback (runs MediaRemote query through Apple-signed /usr/bin/swift)

    private func prepareHelperScript() {
        let path = NSTemporaryDirectory() + "notchkit_mr_helper.swift"
        let script = """
        import Foundation
        let lib = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY)!
        typealias InfoFn = @convention(c) (DispatchQueue, @escaping @convention(block) (CFDictionary?) -> Void) -> Void
        typealias PlayFn = @convention(c) (DispatchQueue, @escaping @convention(block) (Bool) -> Void) -> Void
        let getInfo = unsafeBitCast(dlsym(lib, "MRMediaRemoteGetNowPlayingInfo")!, to: InfoFn.self)
        let getPlay = unsafeBitCast(dlsym(lib, "MRMediaRemoteGetNowPlayingApplicationIsPlaying")!, to: PlayFn.self)
        var n = 0
        var out = ""
        var playing = false
        getInfo(.main) { dict in
            if let d = dict as? [String: Any], !d.isEmpty {
                let t = d["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? ""
                let a = d["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? ""
                let al = d["kMRMediaRemoteNowPlayingInfoAlbum"] as? String ?? ""
                let dur = d["kMRMediaRemoteNowPlayingInfoDuration"] as? Double ?? 0
                let el = d["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? Double ?? 0
                out = "\\(t)\\t\\(a)\\t\\(al)\\t\\(dur)\\t\\(el)"
                if let data = d["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data {
                    out += "\\t" + data.base64EncodedString()
                }
            }
            n += 1; if n == 2 { print("\\(playing)\\t\\(out)"); exit(0) }
        }
        getPlay(.main) { p in
            playing = p
            n += 1; if n == 2 { print("\\(playing)\\t\\(out)"); exit(0) }
        }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 2))
        if !out.isEmpty { print("\\(playing)\\t\\(out)") }
        """
        try? script.write(toFile: path, atomically: true, encoding: .utf8)
        helperScriptPath = path
    }

    private func fetchViaHelper() {
        guard let scriptPath = helperScriptPath else { return }
        // Don't stack up processes
        guard helperProcess == nil || !helperProcess!.isRunning else { return }

        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/swift")
        task.arguments = [scriptPath]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice

        task.terminationHandler = { [weak self] _ in
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let output = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !output.isEmpty else {
                return
            }
            DispatchQueue.main.async { self?.parseHelperOutput(output) }
        }

        do {
            try task.launch()
            helperProcess = task
        } catch {
            Logger.media.error("Helper launch failed: \(error.localizedDescription)")
        }
    }

    private func parseHelperOutput(_ output: String) {
        // Format: "true/false\ttitle\tartist\talbum\tduration\telapsed[\tbase64artwork]"
        let fields = output.components(separatedBy: "\t")
        guard fields.count >= 6 else { return }

        let playing = fields[0] == "true"
        let title = fields[1]
        let artist = fields[2]
        let album = fields[3]
        let duration = TimeInterval(fields[4])
        let elapsed = TimeInterval(fields[5])

        guard !title.isEmpty else {
            if track != nil {
                track = nil
                artworkImage = nil
                isPlaying = false
            }
            return
        }

        var dict: [String: Any] = [
            MRInfoKey.title: title,
            MRInfoKey.artist: artist,
            MRInfoKey.album: album,
            // Use current time as timestamp so estimatedPosition() can
            // interpolate real-time progress between polls.
            MRInfoKey.timestamp: Date().timeIntervalSinceReferenceDate,
        ]
        if let d = duration { dict[MRInfoKey.duration] = d }
        if let e = elapsed { dict[MRInfoKey.elapsedTime] = e }

        let info = NowPlayingInfo(dictionary: dict)
        if info.title != track?.title || info.artist != track?.artist {
            Logger.media.info("Now playing: \(info.title) — \(info.artist)")
        }
        track = info
        isPlaying = playing

        // Artwork (base64 in field 6 if present)
        if fields.count >= 7, !fields[6].isEmpty,
           let artData = Data(base64Encoded: fields[6]) {
            artworkImage = artworkCache.image(for: artData)
        }
    }

    // MARK: - Notification Handlers

    @objc private func infoDidChange(_ notification: Notification) {
        guard !useHelperFallback else { return }
        fetchNowPlaying()
    }

    @objc private func playStateDidChange(_ notification: Notification) {
        guard !useHelperFallback else { return }
        fetchPlaybackState()
    }
}
