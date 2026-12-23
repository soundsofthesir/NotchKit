import SwiftUI

/// First-launch onboarding walkthrough. Presents 4 pages teaching core
/// interactions, then dismisses permanently via AppStorage.
struct OnboardingView: View {

    let onDismiss: () -> Void
    @State private var currentPage = 0

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "sparkles",
            title: "Welcome to NotchKit",
            body: "Your MacBook notch is now a powerful dashboard.\nHover or click the notch to reveal your widgets."
        ),
        OnboardingPage(
            icon: "hand.point.up.left",
            title: "Open & Close",
            body: "Hover over the notch to peek, click to open.\nSwipe down to open, swipe up to close.\nUse ⌥N anywhere to toggle."
        ),
        OnboardingPage(
            icon: "command",
            title: "Resize & Reorder",
            body: "Hold ⌘ to show resize handles on each widget.\nDrag handles to resize, drag widgets to reorder.\nWidgets snap to a grid by default."
        ),
        OnboardingPage(
            icon: "gearshape",
            title: "Make It Yours",
            body: "Click the gear icon in the nook to open Settings.\nChoose presets, toggle widgets, adjust animations.\nRight-click the menu bar icon for quick access."
        ),
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Page content
            pageContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()
                .opacity(0.2)

            // Bottom bar: dots + button
            HStack {
                // Page dots
                HStack(spacing: 6) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        Circle()
                            .fill(.white.opacity(index == currentPage ? 0.8 : 0.2))
                            .frame(width: 6, height: 6)
                    }
                }

                Spacer()

                Button(action: advance) {
                    Text(isLastPage ? "Get Started" : "Next")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.accentColor)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(width: 420, height: 300)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.black.opacity(0.92))
                .shadow(color: .black.opacity(0.5), radius: 30, y: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Page Content

    @ViewBuilder
    private var pageContent: some View {
        let page = pages[currentPage]

        VStack(spacing: 16) {
            Image(systemName: page.icon)
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(.white.opacity(0.7))
                .frame(height: 44)

            Text(page.title)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)

            Text(page.body)
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 32)
        .id(currentPage)
        .transition(.asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        ))
    }

    // MARK: - Navigation

    private var isLastPage: Bool { currentPage == pages.count - 1 }

    private func advance() {
        if isLastPage {
            onDismiss()
        } else {
            withAnimation(DesignTokens.springDefault) {
                currentPage += 1
            }
        }
    }
}

// MARK: - Page Model

private struct OnboardingPage {
    let icon: String
    let title: String
    let body: String
}
