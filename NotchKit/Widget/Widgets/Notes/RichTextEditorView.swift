import SwiftUI
import AppKit

/// NSViewRepresentable wrapping NSTextView for rich text editing.
/// Supports bold, italic, underline, and font sizes via the standard macOS
/// text system (NSAttributedString). No third-party dependencies.
struct RichTextEditorView: NSViewRepresentable {

    @Binding var text: String
    let isCodeMode: Bool

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        guard let textView = scrollView.documentView as? NSTextView else {
            return scrollView
        }

        textView.delegate = context.coordinator
        textView.isRichText = !isCodeMode
        textView.allowsUndo = true
        textView.isEditable = true
        textView.isSelectable = true
        textView.usesFontPanel = !isCodeMode
        textView.usesRuler = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false

        // Appearance
        textView.backgroundColor = .clear
        textView.textColor = .white.withAlphaComponent(0.9)
        textView.insertionPointColor = .white
        textView.selectedTextAttributes = [
            .backgroundColor: NSColor.white.withAlphaComponent(0.2)
        ]
        textView.textContainerInset = NSSize(width: 4, height: 4)

        // Font
        if isCodeMode {
            textView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        } else {
            textView.font = NSFont.systemFont(ofSize: 12)
        }

        // Set initial text
        textView.string = text

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }

        // Only update if the text has changed externally (not from user typing)
        if textView.string != text && !context.coordinator.isEditing {
            textView.string = text
        }

        // Update font for code mode changes
        if isCodeMode {
            textView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
            textView.isRichText = false
        } else {
            textView.font = NSFont.systemFont(ofSize: 12)
            textView.isRichText = true
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        @Binding var text: String
        var isEditing = false

        init(text: Binding<String>) {
            _text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            isEditing = true
            text = textView.string
            isEditing = false
        }

        func textDidBeginEditing(_ notification: Notification) {
            isEditing = true
        }

        func textDidEndEditing(_ notification: Notification) {
            isEditing = false
        }
    }
}
