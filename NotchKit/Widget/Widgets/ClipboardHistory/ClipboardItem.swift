import Foundation
import SwiftData

/// A single clipboard history entry persisted via SwiftData.
@Model
final class ClipboardItem {

    /// The clipboard content type.
    enum ContentType: String, Codable {
        case text
        case url
        case image
        case fileURL
        case other
    }

    var id: UUID
    var contentType: ContentType
    var textContent: String?
    var imageData: Data?
    var timestamp: Date
    var isPinned: Bool

    /// Whether the textContent is encrypted.
    var isEncrypted: Bool = false

    init(contentType: ContentType, textContent: String? = nil, imageData: Data? = nil, isPinned: Bool = false) {
        self.id = UUID()
        self.contentType = contentType
        // Encrypt text on creation
        if let text = textContent, let encrypted = DataEncryption.encrypt(text) {
            self.textContent = encrypted
            self.isEncrypted = true
        } else {
            self.textContent = textContent
            self.isEncrypted = false
        }
        self.imageData = imageData
        self.timestamp = Date()
        self.isPinned = isPinned
    }

    /// Decrypted text content for display.
    var decryptedText: String? {
        guard let text = textContent else { return nil }
        if isEncrypted, let decrypted = DataEncryption.decrypt(text) {
            return decrypted
        }
        return text  // Fallback for unencrypted legacy items
    }

    /// Short preview text for display.
    var preview: String {
        switch contentType {
        case .text, .url, .fileURL:
            guard let text = decryptedText else { return "(empty)" }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.count > 80 {
                return String(trimmed.prefix(80)) + "..."
            }
            return trimmed
        case .image:
            return "Image"
        case .other:
            return "Clipboard data"
        }
    }

    var systemImage: String {
        switch contentType {
        case .text: "doc.text"
        case .url: "link"
        case .image: "photo"
        case .fileURL: "doc"
        case .other: "clipboard"
        }
    }
}
