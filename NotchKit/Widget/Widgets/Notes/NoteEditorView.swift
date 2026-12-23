import SwiftUI

/// Editor for a single note. Uses RichTextEditorView (NSTextView-backed) for
/// proper text editing, bold/italic support in rich mode, and monospace in code mode.
struct NoteEditorView: View {

    @Bindable var note: NoteModel
    @Environment(NotesManager.self) private var manager

    var body: some View {
        VStack(spacing: 0) {
            // Title bar
            HStack(spacing: 8) {
                TextField("Title", text: $note.title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .accessibilityLabel("Note title")

                Spacer()

                Button(action: { manager.toggleCodeMode() }) {
                    Image(systemName: note.isCodeMode ? "chevron.left.forwardslash.chevron.right" : "text.alignleft")
                        .font(.system(size: 10))
                        .foregroundStyle(note.isCodeMode ? .cyan : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(note.isCodeMode ? "Switch to rich text" : "Switch to code mode")

                Button(action: { manager.togglePin(note) }) {
                    Image(systemName: note.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 10))
                        .foregroundStyle(note.isPinned ? .yellow : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(note.isPinned ? "Unpin note" : "Pin note")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            Divider().opacity(0.3)

            // Rich text editor (NSTextView-backed)
            RichTextEditorView(text: $note.content, isCodeMode: note.isCodeMode)
                .onChange(of: note.content) { _, _ in
                    manager.saveCurrentNote()
                }
        }
    }
}
