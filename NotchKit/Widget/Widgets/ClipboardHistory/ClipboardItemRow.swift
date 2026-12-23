import ImageIO
import SwiftUI

/// A single row in the clipboard history list.
struct ClipboardItemRow: View {

    let item: ClipboardItem
    let onCopy: () -> Void
    let onPin: () -> Void
    let onDelete: () -> Void

    @State private var showCopied = false

    var body: some View {
        HStack(spacing: 8) {
            // Type icon
            Image(systemName: showCopied ? "checkmark.circle.fill" : item.systemImage)
                .font(.system(size: 10))
                .foregroundStyle(showCopied ? .green : .white.opacity(0.4))
                .frame(width: 16)
                .contentTransition(.symbolEffect(.replace))

            // Content preview
            Group {
                if item.contentType == .image, let image = ClipboardThumbnailCache.thumbnail(for: item) {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 30, height: 20)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }

                if showCopied {
                    Text("Copied!")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.green)
                        .lineLimit(1)
                        .transition(.opacity)
                } else {
                    Text(item.preview)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                        .transition(.opacity)
                }
            }

            Spacer()

            // Pin indicator
            if item.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(.yellow.opacity(0.6))
            }

            // Timestamp
            Text(relativeTime)
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(.white.opacity(0.3))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(showCopied ? .green.opacity(0.12) : .white.opacity(0.001))
        )
        .contentShape(Rectangle())
        .onTapGesture { copyWithFeedback() }
        .contextMenu {
            Button("Copy") { copyWithFeedback() }
            Button(item.isPinned ? "Unpin" : "Pin") { onPin() }
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
    }

    private func copyWithFeedback() {
        onCopy()
        withAnimation(.easeInOut(duration: 0.15)) { showCopied = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            withAnimation(.easeInOut(duration: 0.25)) { showCopied = false }
        }
    }

    private var relativeTime: String {
        let interval = Date().timeIntervalSince(item.timestamp)
        if interval < 60 { return "now" }
        if interval < 3600 { return "\(Int(interval / 60))m" }
        if interval < 86400 { return "\(Int(interval / 3600))h" }
        return "\(Int(interval / 86400))d"
    }
}

// MARK: - Thumbnail Cache

/// Small decoded previews of image clipboard items, keyed by item id.
///
/// Rows used to decode the full image with `NSImage(data:)` inside `body`,
/// on every render. A screenshot is megabytes, and every visible row
/// rendered together as the nook opened.
@MainActor
enum ClipboardThumbnailCache {

    /// Covers the 30x20 pt preview at 2x with room to spare.
    private static let maxPixelSize = 80
    private static let cache: NSCache<NSUUID, NSImage> = {
        let cache = NSCache<NSUUID, NSImage>()
        cache.countLimit = 100
        return cache
    }()

    static func thumbnail(for item: ClipboardItem) -> NSImage? {
        let key = item.id as NSUUID
        if let cached = cache.object(forKey: key) { return cached }
        guard let data = item.imageData, let image = downsample(data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    private static func downsample(_ data: Data) -> NSImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return NSImage(cgImage: cgImage, size: .zero)
    }
}
