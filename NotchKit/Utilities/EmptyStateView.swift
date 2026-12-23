import SwiftUI

/// Reusable empty state placeholder with icon, title, and optional subtitle.
/// Used across the nook, settings panes, and individual widgets for visual consistency.
struct EmptyStateView: View {

    let systemImage: String
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 28))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.callout)
                .foregroundStyle(.secondary)
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

/// Compact loading indicator for use inside widget views (dark background context).
struct WidgetLoadingView: View {

    var message: String = "Loading..."

    var body: some View {
        VStack(spacing: 6) {
            ProgressView()
                .scaleEffect(0.6)
            Text(message)
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Animated shimmer skeleton for widget loading states.
/// Shows placeholder bars that pulse with a sweep animation.
struct SkeletonView: View {

    var rows: Int = 3

    @State private var shimmerOffset: CGFloat = -1

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(0..<rows, id: \.self) { i in
                skeletonBar(width: i == 0 ? 0.7 : (i % 2 == 0 ? 0.5 : 0.85))
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // The nook stays mounted while closed, and a repeatForever animation
        // would keep rendering at display rate behind it. Run only while shown.
        .onAppear { setShimmering(NookVisibility.shared.isVisible) }
        .onChange(of: NookVisibility.shared.isVisible) { _, visible in
            setShimmering(visible)
        }
    }

    private func setShimmering(_ on: Bool) {
        if on {
            withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                shimmerOffset = 2
            }
        } else {
            // A non-animated write replaces (and so stops) the repeating animation.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { shimmerOffset = -1 }
        }
    }

    @ViewBuilder
    private func skeletonBar(width fraction: CGFloat) -> some View {
        GeometryReader { geo in
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(.white.opacity(0.06))
                .frame(width: geo.size.width * fraction)
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.clear, .white.opacity(0.04), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * 0.4)
                        .offset(x: geo.size.width * shimmerOffset)
                )
                .clipped()
        }
        .frame(height: 8)
    }
}

/// Compact error view for use inside widget views with optional retry.
struct WidgetErrorView: View {

    let message: String
    var systemImage: String = "exclamationmark.triangle"
    var onRetry: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 18))
                .foregroundStyle(.white.opacity(0.3))
            Text(message)
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.4))
                .multilineTextAlignment(.center)
                .lineLimit(2)
            if let onRetry {
                Button("Retry", action: onRetry)
                    .font(.system(size: 9))
                    .buttonStyle(.plain)
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(.white.opacity(0.08))
                    )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
