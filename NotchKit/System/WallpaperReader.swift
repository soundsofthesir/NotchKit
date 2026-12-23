import AppKit
import Observation
import os

/// Reads the current desktop wallpaper for color extraction and theming.
@Observable
final class WallpaperReader {

    var wallpaperImage: NSImage?
    var dominantColor: NSColor?

    func refresh() {
        guard let screen = NSScreen.preferred,
              let url = NSWorkspace.shared.desktopImageURL(for: screen) else {
            Logger.app.debug("No wallpaper URL for built-in screen")
            return
        }

        wallpaperImage = NSImage(contentsOf: url)

        // Extract a dominant color from the top-center area (behind the notch)
        if let image = wallpaperImage {
            dominantColor = extractColor(from: image)
        }
    }

    /// Sample a color from the top-center of the image (where the notch sits).
    private func extractColor(from image: NSImage) -> NSColor? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }

        let width = cgImage.width
        let height = cgImage.height

        // Sample a small area at top-center
        let sampleRect = CGRect(
            x: width / 2 - 10,
            y: 0,  // Top of image
            width: 20,
            height: 20
        )

        guard let cropped = cgImage.cropping(to: sampleRect) else {
            return nil
        }
        let bitmap = NSBitmapImageRep(cgImage: cropped)

        // Average color of the sample area
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        var count: CGFloat = 0

        for x in 0..<bitmap.pixelsWide {
            for y in 0..<bitmap.pixelsHigh {
                if let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) {
                    r += color.redComponent
                    g += color.greenComponent
                    b += color.blueComponent
                    a += color.alphaComponent
                    count += 1
                }
            }
        }

        guard count > 0 else { return nil }
        return NSColor(red: r / count, green: g / count, blue: b / count, alpha: a / count)
    }
}
