import SwiftUI

/// Displays album artwork with configurable corner radius and a placeholder
/// when no artwork is available.
struct AlbumArtView: View {

    let image: NSImage?
    var cornerRadius: CGFloat = 8
    var size: CGFloat = 80

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    @ViewBuilder
    private var placeholder: some View {
        ZStack {
            LinearGradient(
                colors: [.purple.opacity(0.3), .blue.opacity(0.3)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: "music.note")
                .font(.system(size: size * 0.35))
                .foregroundStyle(.white.opacity(0.5))
        }
    }
}
