import Foundation
import SwiftData

/// A single to-do item persisted via SwiftData.
@Model
final class TodoItem {

    var id: UUID
    var title: String
    var isCompleted: Bool
    var createdAt: Date
    var completedAt: Date?

    init(title: String) {
        self.id = UUID()
        self.title = title
        self.isCompleted = false
        self.createdAt = Date()
    }
}
