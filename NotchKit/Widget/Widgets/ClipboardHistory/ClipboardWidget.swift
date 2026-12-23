import SwiftUI
import SwiftData

/// Clipboard History widget -- tracks and displays recent clipboard items.
/// Click any item to re-copy it. Supports text, URLs, and images.
struct ClipboardHistoryWidget: NookWidget {

    let manager: ClipboardManager
    let modelContainer: ModelContainer

    var identifier: WidgetIdentifier { .clipboardHistory }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        ClipboardListView()
            .environment(manager)
    }

    func settingsView() -> some View {
        ClipboardSettings()
    }

    func onActivate() {
        manager.start(modelContainer: modelContainer)
    }

    func onDeactivate() {
        manager.stop()
    }
}
