import Foundation

/// Decoded now-playing metadata from MediaRemote.
struct NowPlayingInfo: Equatable {
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval?
    let elapsedTime: TimeInterval?
    let timestamp: Date?
    let artworkMIMEType: String?

    /// Parse from the raw CFDictionary returned by MRMediaRemoteGetNowPlayingInfo.
    init(dictionary: [String: Any]) {
        title = dictionary[MRInfoKey.title] as? String ?? "Unknown Title"
        artist = dictionary[MRInfoKey.artist] as? String ?? "Unknown Artist"
        album = dictionary[MRInfoKey.album] as? String ?? ""
        duration = dictionary[MRInfoKey.duration] as? TimeInterval
        elapsedTime = dictionary[MRInfoKey.elapsedTime] as? TimeInterval
        artworkMIMEType = dictionary[MRInfoKey.artworkMIME] as? String

        if let ts = dictionary[MRInfoKey.timestamp] as? TimeInterval {
            timestamp = Date(timeIntervalSinceReferenceDate: ts)
        } else {
            timestamp = nil
        }
    }

    /// Compute the estimated current playback position by adding real-time elapsed
    /// since the last reported timestamp.
    func estimatedPosition() -> TimeInterval? {
        guard let elapsed = elapsedTime else { return nil }
        guard let ts = timestamp else { return elapsed }
        let realTimeElapsed = Date().timeIntervalSinceReferenceDate - ts.timeIntervalSinceReferenceDate
        return elapsed + max(0, realTimeElapsed)
    }

    /// Format a TimeInterval as "m:ss".
    static func formatTime(_ time: TimeInterval?) -> String {
        guard let time, time.isFinite, time >= 0 else { return "--:--" }
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
