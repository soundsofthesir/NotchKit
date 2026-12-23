import SwiftUI

/// Sidebar-style list of notes for the notes widget.
struct NoteListView: View {

    @Environment(NotesManager.self) private var manager

    var body: some View {
        VStack(spacing: 4) {
            // New note button
            Button(action: { manager.createNote() }) {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 9))
                    Text("New Note")
                        .font(.system(size: 10))
                }
                .foregroundStyle(.white.opacity(0.6))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(.white.opacity(0.08))
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 6)

            // Notes list
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 2) {
                    ForEach(manager.notes, id: \.id) { note in
                        noteRow(note)
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func noteRow(_ note: NoteModel) -> some View {
        let isSelected = manager.selectedNoteID == note.id

        Button(action: { manager.selectedNoteID = note.id }) {
            HStack(spacing: 6) {
                if note.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 7))
                        .foregroundStyle(.yellow.opacity(0.6))
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(note.title)
                        .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(.white.opacity(isSelected ? 1 : 0.7))
                        .lineLimit(1)
                    Text(note.preview)
                        .font(.system(size: 8))
                        .foregroundStyle(.white.opacity(0.35))
                        .lineLimit(1)
                }
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(isSelected ? .white.opacity(0.1) : .clear)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Delete", role: .destructive) { manager.deleteNote(note) }
        }
    }
}
