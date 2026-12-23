import Foundation
import SwiftData
import Observation
import os

/// Manages notes lifecycle, CRUD operations, and expanded note window state.
@Observable
final class NotesManager {

    var notes: [NoteModel] = []
    var selectedNoteID: UUID?
    var isExpanded: Bool = false

    private var modelContext: ModelContext?

    var selectedNote: NoteModel? {
        guard let id = selectedNoteID else { return notes.first }
        return notes.first { $0.id == id }
    }

    // MARK: - Lifecycle

    func start(modelContainer: ModelContainer) {
        let context = ModelContext(modelContainer)
        self.modelContext = context
        loadNotes()

        // Create a default note if none exist
        if notes.isEmpty {
            createNote(title: "Welcome", content: "Your first note. Type anything here.")
        }
    }

    // MARK: - CRUD

    func createNote(title: String = "Untitled", content: String = "") {
        let note = NoteModel(title: title, content: content)
        modelContext?.insert(note)
        saveContext()
        loadNotes()
        selectedNoteID = note.id
    }

    func deleteNote(_ note: NoteModel) {
        if selectedNoteID == note.id {
            selectedNoteID = nil
        }
        modelContext?.delete(note)
        saveContext()
        loadNotes()
    }

    func saveCurrentNote() {
        guard let note = selectedNote else { return }
        note.updatedAt = Date()
        saveContext()
    }

    func toggleCodeMode() {
        guard let note = selectedNote else { return }
        note.isCodeMode.toggle()
        saveContext()
    }

    func togglePin(_ note: NoteModel) {
        note.isPinned.toggle()
        saveContext()
        loadNotes()
    }

    private func saveContext() {
        guard let context = modelContext else { return }
        do {
            try context.save()
        } catch {
            Logger.app.error("Failed to save notes context: \(error.localizedDescription)")
        }
    }

    // MARK: - Loading

    private func loadNotes() {
        guard let context = modelContext else { return }
        let descriptor = FetchDescriptor<NoteModel>(
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        let fetched = (try? context.fetch(descriptor)) ?? []
        // Pinned first, then by date
        notes = fetched.sorted { a, b in
            if a.isPinned != b.isPinned { return a.isPinned }
            return a.updatedAt > b.updatedAt
        }
    }
}
