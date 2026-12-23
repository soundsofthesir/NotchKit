import SwiftUI
import SwiftData

/// Notes widget -- quick notes with text and code mode.
struct NotesWidget: NookWidget {

    let manager: NotesManager
    let modelContainer: ModelContainer

    var identifier: WidgetIdentifier { .notes }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        NotesWidgetView()
            .environment(manager)
    }

    func onActivate() {
        manager.start(modelContainer: modelContainer)
    }
}

/// Main notes widget view: note list on the left, editor on the right.
struct NotesWidgetView: View {

    @Environment(NotesManager.self) private var manager

    var body: some View {
        HStack(spacing: 0) {
            // Note list (narrow sidebar)
            NoteListView()
                .frame(width: 90)

            Divider().opacity(0.2)

            // Editor
            if let note = manager.selectedNote {
                NoteEditorView(note: note)
            } else {
                noNoteSelected
            }
        }
        .padding(4)
    }

    @ViewBuilder
    private var noNoteSelected: some View {
        VStack(spacing: 6) {
            Image(systemName: "note.text")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text("Select a note")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
