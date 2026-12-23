import SwiftUI

/// Quick Peek popup view -- appears briefly above the notch area.
struct QuickPeekView: View {

    @Environment(QuickPeekManager.self) private var manager

    var body: some View {
        if manager.isShowing, let content = manager.currentPeek {
            peekContent(content)
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(DesignTokens.springDefault, value: manager.isShowing)
                .onTapGesture { manager.dismiss() }
        }
    }

    @ViewBuilder
    private func peekContent(_ content: QuickPeekManager.PeekContent) -> some View {
        HStack(spacing: 8) {
            peekIcon(content)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.7))

            VStack(alignment: .leading, spacing: 1) {
                Text(peekTitle(content))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(peekSubtitle(content))
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
        )
    }

    private func peekIcon(_ content: QuickPeekManager.PeekContent) -> Image {
        switch content {
        case .songChange: Image(systemName: "music.note")
        case .upcomingEvent: Image(systemName: "calendar")
        case .pomodoroPhase: Image(systemName: "timer")
        }
    }

    private func peekTitle(_ content: QuickPeekManager.PeekContent) -> String {
        switch content {
        case .songChange(let title, _): title
        case .upcomingEvent(let title, _): title
        case .pomodoroPhase(let phase, _): phase
        }
    }

    private func peekSubtitle(_ content: QuickPeekManager.PeekContent) -> String {
        switch content {
        case .songChange(_, let artist): artist
        case .upcomingEvent(_, let min): "in \(min) minutes"
        case .pomodoroPhase(_, let time): time
        }
    }
}
