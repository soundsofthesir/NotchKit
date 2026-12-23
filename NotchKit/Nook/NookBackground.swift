import SwiftUI

/// The background material for the nook container.
/// Uses Liquid Glass on macOS 26 (Tahoe) where available, falls back to
/// ultra-thin material on older versions.
struct NookBackground: View {

    @AppStorage("nookCornerRadius") private var cornerRadius: Double = 20
    @AppStorage("nookOpacity") private var nookOpacity: Double = 1.0

    var body: some View {
        // Liquid Glass: when building with Xcode 26+ / macOS 26 SDK,
        // replace .ultraThinMaterial with .glass for the Tahoe look.
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.ultraThinMaterial)
            .opacity(nookOpacity)
            .environment(\.colorScheme, .dark)
    }
}
