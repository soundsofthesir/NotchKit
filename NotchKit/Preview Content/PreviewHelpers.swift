import SwiftUI

/// Preview helpers for SwiftUI Previews with mock data.
enum PreviewHelpers {

    /// A mock AppState for previews. SwiftUI previews already run on the main actor.
    @MainActor
    static var mockAppState: AppState {
        let state = AppState()
        state.isNotchAvailable = true
        state.notchGeometry = .default
        return state
    }

    /// A mock NowPlayingInfo for previews.
    static var mockTrack: NowPlayingInfo {
        NowPlayingInfo(dictionary: [
            "kMRMediaRemoteNowPlayingInfoTitle": "Bohemian Rhapsody",
            "kMRMediaRemoteNowPlayingInfoArtist": "Queen",
            "kMRMediaRemoteNowPlayingInfoAlbum": "A Night at the Opera",
            "kMRMediaRemoteNowPlayingInfoDuration": 354.0,
            "kMRMediaRemoteNowPlayingInfoElapsedTime": 120.0
        ])
    }
}
