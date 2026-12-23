import SwiftUI

/// Full media player view: album art, track info, transport controls, and progress.
struct MediaPlayerView: View {

    @Environment(NowPlayingController.self) private var controller
    @AppStorage("albumCornerRadius") private var albumCornerRadius: Double = 8

    var body: some View {
        Group {
            if controller.hasMedia {
                playerContent
            } else {
                noMediaView
            }
        }
        .padding(12)
    }

    // MARK: - Player Content

    @ViewBuilder
    private var playerContent: some View {
        HStack(spacing: 12) {
            // Album art
            AlbumArtView(
                image: controller.artworkImage,
                cornerRadius: CGFloat(albumCornerRadius),
                size: 72
            )

            // Track info + controls
            VStack(alignment: .leading, spacing: 6) {
                // Title
                Text(controller.track?.title ?? "Unknown")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                // Artist - Album
                Text(artistAlbumText)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)

                Spacer(minLength: 2)

                // Progress bar
                progressBar

                // Controls + spectrograph
                HStack(spacing: 8) {
                    MediaControlsView()
                    Spacer()
                    AudioSpectrographView(
                        isPlaying: controller.isPlaying,
                        barCount: 8,
                        color: .white,
                        minHeight: 2,
                        maxHeight: 14,
                        barWidth: 2,
                        spacing: 1.5
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Progress Bar

    @ViewBuilder
    private var progressBar: some View {
        let position = controller.track?.estimatedPosition() ?? 0
        let duration = controller.track?.duration ?? 1

        VStack(spacing: 2) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    // Track
                    Capsule()
                        .fill(.white.opacity(0.15))
                        .frame(height: 3)

                    // Progress
                    Capsule()
                        .fill(.white.opacity(0.6))
                        .frame(width: progressWidth(position: position, duration: duration, totalWidth: geo.size.width), height: 3)
                }
            }
            .frame(height: 3)

            // Time labels
            HStack {
                Text(NowPlayingInfo.formatTime(position))
                Spacer()
                Text(NowPlayingInfo.formatTime(duration))
            }
            .font(.system(size: 9).monospacedDigit())
            .foregroundStyle(.white.opacity(0.4))
        }
    }

    private func progressWidth(position: TimeInterval, duration: TimeInterval, totalWidth: CGFloat) -> CGFloat {
        guard duration > 0 else { return 0 }
        let fraction = min(1, max(0, position / duration))
        return totalWidth * fraction
    }

    // MARK: - Helpers

    private var artistAlbumText: String {
        guard let track = controller.track else { return "" }
        if track.album.isEmpty {
            return track.artist
        }
        return "\(track.artist) — \(track.album)"
    }

    // MARK: - No Media

    @ViewBuilder
    private var noMediaView: some View {
        VStack(spacing: 8) {
            Image(systemName: "music.note")
                .font(.system(size: 24))
                .foregroundStyle(.white.opacity(0.3))
            Text("No media playing")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
