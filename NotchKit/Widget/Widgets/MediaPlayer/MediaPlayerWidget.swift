import SwiftUI

/// Media Player widget -- shows now-playing info and playback controls
/// for any app using MediaRemote (Apple Music, Spotify, YouTube, etc.).
struct MediaPlayerWidget: NookWidget {

    let controller: NowPlayingController

    var identifier: WidgetIdentifier { .mediaPlayer }
    var size: WidgetSize { .large }

    func body(context: WidgetContext) -> some View {
        MediaPlayerView()
            .environment(controller)
    }

    func settingsView() -> some View {
        MediaPlayerSettings()
    }

    func liveActivityView(context: WidgetContext) -> some View {
        // Compact now-playing indicator for the closed notch
        HStack(spacing: 6) {
            if let image = controller.artworkImage {
                Image(nsImage: image)
                    .resizable()
                    .frame(width: 16, height: 16)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
            if let title = controller.track?.title {
                Text(title)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }
        }
    }

    func onActivate() {
        controller.start()
    }

    func onDeactivate() {
        controller.stop()
    }
}
