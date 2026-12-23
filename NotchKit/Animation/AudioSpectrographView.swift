import SwiftUI
import AppKit

/// Animated audio spectrum bars that react to music playback.
/// Uses a timer-driven animation (no CVDisplayLink needed for this frame rate).
/// Bars animate between random target heights when playing, settle to minimum when paused.
struct AudioSpectrographView: View {

    let isPlaying: Bool
    var barCount: Int = 5
    var color: Color = .white
    var minHeight: CGFloat = 3
    var maxHeight: CGFloat = 20
    var barWidth: CGFloat = 3
    var spacing: CGFloat = 2

    @State private var heights: [CGFloat] = []
    @State private var timer: Timer?

    var body: some View {
        HStack(alignment: .center, spacing: spacing) {
            ForEach(0..<barCount, id: \.self) { index in
                RoundedRectangle(cornerRadius: barWidth / 2)
                    .fill(color.opacity(0.7))
                    .frame(width: barWidth, height: barHeight(at: index))
            }
        }
        .onAppear { initHeights() }
        .onChange(of: shouldAnimate) { _, animate in
            if animate { startAnimating() } else { stopAnimating() }
        }
        .onDisappear { stopAnimating() }
    }

    /// The nook stays mounted while closed; don't animate bars nobody can see.
    private var shouldAnimate: Bool {
        isPlaying && NookVisibility.shared.isVisible
    }

    private func barHeight(at index: Int) -> CGFloat {
        guard index < heights.count else { return minHeight }
        return heights[index]
    }

    private func initHeights() {
        heights = Array(repeating: minHeight, count: barCount)
        if shouldAnimate { startAnimating() }
    }

    private func startAnimating() {
        stopAnimating()
        timer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { _ in
            withAnimation(.easeInOut(duration: 0.15)) {
                for i in 0..<heights.count {
                    heights[i] = CGFloat.random(in: minHeight...maxHeight)
                }
            }
        }
    }

    private func stopAnimating() {
        timer?.invalidate()
        timer = nil
        withAnimation(.easeOut(duration: 0.4)) {
            for i in 0..<heights.count {
                heights[i] = minHeight
            }
        }
    }
}

/// Larger spectrograph variant for the media player widget.
struct MediaSpectrographView: View {

    @Environment(NowPlayingController.self) private var controller

    var body: some View {
        AudioSpectrographView(
            isPlaying: controller.isPlaying,
            barCount: 12,
            color: .white,
            minHeight: 2,
            maxHeight: 16,
            barWidth: 2,
            spacing: 1.5
        )
    }
}
