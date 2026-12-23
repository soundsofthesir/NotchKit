import AppKit
import SwiftData
import Observation
import os

/// Monitors NSPasteboard for changes and maintains a clipboard history
/// persisted via SwiftData.
@Observable
final class ClipboardManager {

    var items: [ClipboardItem] = []

    private var modelContext: ModelContext?
    private var pollTimer: Timer?
    private var lastChangeCount: Int = 0
    private let maxItems: Int

    init(maxItems: Int = 50) {
        self.maxItems = maxItems
    }

    // MARK: - Lifecycle

    func start(modelContainer: ModelContainer) {
        let context = ModelContext(modelContainer)
        self.modelContext = context

        loadHistory()

        // Poll NSPasteboard.general.changeCount every 0.5 seconds.
        // There is no notification API for pasteboard changes on macOS.
        lastChangeCount = NSPasteboard.general.changeCount
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkForChanges()
        }

        Logger.clipboard.info("ClipboardManager started, loaded \(self.items.count) items")
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    // MARK: - Copy to Pasteboard

    func copyToClipboard(_ item: ClipboardItem) {
        let pb = NSPasteboard.general
        pb.clearContents()

        switch item.contentType {
        case .text, .url, .fileURL:
            if let text = item.decryptedText {
                pb.setString(text, forType: .string)
            }
        case .image:
            if let data = item.imageData {
                pb.setData(data, forType: .tiff)
            }
        case .other:
            break
        }

        // Update changeCount so we don't re-capture our own paste
        lastChangeCount = pb.changeCount
        Logger.clipboard.debug("Copied item back to clipboard: \(item.contentType.rawValue)")
    }

    // MARK: - Pin / Delete

    func togglePin(_ item: ClipboardItem) {
        item.isPinned.toggle()
        saveContext()
        loadHistory()
    }

    func delete(_ item: ClipboardItem) {
        modelContext?.delete(item)
        saveContext()
        loadHistory()
    }

    func clearAll() {
        for item in items where !item.isPinned {
            modelContext?.delete(item)
        }
        saveContext()
        loadHistory()
    }

    // MARK: - Private

    private func checkForChanges() {
        let currentCount = NSPasteboard.general.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount
        captureCurrentClipboard()
    }

    private func captureCurrentClipboard() {
        let pb = NSPasteboard.general

        // Try text first
        if let string = pb.string(forType: .string), !string.isEmpty {
            let type: ClipboardItem.ContentType
            if let url = URL(string: string), url.scheme != nil {
                type = .url
            } else {
                type = .text
            }

            // Skip duplicate of the most recent item
            if let latest = items.first, latest.decryptedText == string, !latest.isPinned {
                return
            }

            let item = ClipboardItem(contentType: type, textContent: string)
            modelContext?.insert(item)
            Logger.clipboard.debug("Captured \(type.rawValue): \(string.prefix(40))")
        }
        // Try image
        else if let data = pb.data(forType: .tiff) {
            let item = ClipboardItem(contentType: .image, imageData: data)
            modelContext?.insert(item)
            Logger.clipboard.debug("Captured image (\(data.count) bytes)")
        }

        saveContext()
        trimHistory()
        loadHistory()
    }

    private func loadHistory() {
        guard let context = modelContext else { return }
        var descriptor = FetchDescriptor<ClipboardItem>(
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        descriptor.fetchLimit = maxItems
        let fetched = (try? context.fetch(descriptor)) ?? []
        // Sort pinned items to top client-side
        items = fetched.sorted { a, b in
            if a.isPinned != b.isPinned { return a.isPinned }
            return a.timestamp > b.timestamp
        }
    }

    private func trimHistory() {
        guard items.count > maxItems else { return }
        let unpinned = items.filter { !$0.isPinned }
        let excess = unpinned.dropFirst(maxItems)
        for item in excess {
            modelContext?.delete(item)
        }
        saveContext()
    }

    private func saveContext() {
        guard let context = modelContext else { return }
        do {
            try context.save()
        } catch {
            Logger.clipboard.error("Failed to save clipboard context: \(error.localizedDescription)")
        }
    }
}
