import Foundation

// MARK: - MediaRemote Command Constants

/// Commands that can be sent via MRMediaRemoteSendCommand.
enum MRCommand: UInt32 {
    case play = 0
    case pause = 1
    case togglePlayPause = 2
    case stop = 3
    case nextTrack = 4
    case previousTrack = 5
}

// MARK: - C Function Pointer Types

/// MRMediaRemoteGetNowPlayingInfo(dispatch_queue_t, ^(CFDictionary))
typealias MRGetNowPlayingInfoFn = @convention(c) (
    DispatchQueue,
    @escaping @convention(block) (CFDictionary?) -> Void
) -> Void

/// MRMediaRemoteRegisterForNowPlayingNotifications(dispatch_queue_t)
typealias MRRegisterNotificationsFn = @convention(c) (DispatchQueue) -> Void

/// MRMediaRemoteUnregisterForNowPlayingNotifications()
typealias MRUnregisterNotificationsFn = @convention(c) () -> Void

/// MRMediaRemoteSendCommand(UInt32, NSDictionary?) -> Bool
typealias MRSendCommandFn = @convention(c) (UInt32, NSDictionary?) -> Bool

/// MRMediaRemoteGetNowPlayingApplicationIsPlaying(dispatch_queue_t, ^(Bool))
typealias MRGetIsPlayingFn = @convention(c) (
    DispatchQueue,
    @escaping @convention(block) (Bool) -> Void
) -> Void

// MARK: - NowPlayingInfo Dictionary Keys

enum MRInfoKey {
    static let title       = "kMRMediaRemoteNowPlayingInfoTitle"
    static let artist      = "kMRMediaRemoteNowPlayingInfoArtist"
    static let album       = "kMRMediaRemoteNowPlayingInfoAlbum"
    static let artworkData = "kMRMediaRemoteNowPlayingInfoArtworkData"
    static let artworkMIME = "kMRMediaRemoteNowPlayingInfoArtworkMIMEType"
    static let duration    = "kMRMediaRemoteNowPlayingInfoDuration"
    static let elapsedTime = "kMRMediaRemoteNowPlayingInfoElapsedTime"
    static let timestamp   = "kMRMediaRemoteNowPlayingInfoTimestamp"
}

// MARK: - Notification Names

extension Notification.Name {
    static let mrNowPlayingInfoDidChange = Notification.Name(
        "kMRMediaRemoteNowPlayingInfoDidChangeNotification"
    )
    static let mrIsPlayingDidChange = Notification.Name(
        "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification"
    )
    static let mrNowPlayingAppDidChange = Notification.Name(
        "kMRMediaRemoteNowPlayingApplicationDidChangeNotification"
    )
}
