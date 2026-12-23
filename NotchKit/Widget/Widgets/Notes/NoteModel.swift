import Foundation
import SwiftData

/// A single note persisted via SwiftData.
@Model
final class NoteModel {

    var id: UUID
    var title: String
    var content: String
    var isCodeMode: Bool
    var codeLanguage: String
    var createdAt: Date
    var updatedAt: Date
    var isPinned: Bool

    init(
        title: String = "Untitled",
        content: String = "",
        isCodeMode: Bool = false,
        codeLanguage: String = "plain",
        isPinned: Bool = false
    ) {
        self.id = UUID()
        self.title = title
        self.content = content
        self.isCodeMode = isCodeMode
        self.codeLanguage = codeLanguage
        self.createdAt = Date()
        self.updatedAt = Date()
        self.isPinned = isPinned
    }

    /// Short preview of the note content.
    var preview: String {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Empty note" }
        if trimmed.count > 60 { return String(trimmed.prefix(60)) + "..." }
        return trimmed
    }
}
