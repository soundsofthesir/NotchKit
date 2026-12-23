import AppKit

/// Thread-safe, memory-pressure-aware cache for album artwork images.
/// Uses NSCache which automatically evicts under memory pressure.
final class ArtworkCache {

    private let cache = NSCache<NSData, NSImage>()

    init(countLimit: Int = 20) {
        cache.countLimit = countLimit
    }

    /// Returns a cached image for the given artwork data, or decodes and caches it.
    func image(for data: Data) -> NSImage? {
        let key = data as NSData

        if let cached = cache.object(forKey: key) {
            return cached
        }

        guard let image = NSImage(data: data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    func clear() {
        cache.removeAllObjects()
    }
}
