import SwiftUI

/// Transport controls: previous, play/pause, next.
struct MediaControlsView: View {

    @Environment(NowPlayingController.self) private var controller

    var body: some View {
        HStack(spacing: 20) {
            Button(action: controller.previousTrack) {
                Image(systemName: "backward.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(WidgetButtonStyle())
            .accessibilityLabel("Previous track")

            Button(action: controller.togglePlayPause) {
                Image(systemName: controller.isPlaying ? "pause.fill" : "play.fill")
                    .contentTransition(.symbolEffect(.replace))
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(WidgetButtonStyle())
            .accessibilityLabel(controller.isPlaying ? "Pause" : "Play")

            Button(action: controller.nextTrack) {
                Image(systemName: "forward.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(WidgetButtonStyle())
            .accessibilityLabel("Next track")
        }
    }
}
