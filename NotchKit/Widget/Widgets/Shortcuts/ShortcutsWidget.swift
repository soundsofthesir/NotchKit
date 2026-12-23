import SwiftUI

/// Shortcuts widget -- run macOS Shortcuts from the nook.
struct ShortcutsWidget: NookWidget {

    let manager: ShortcutsManager

    var identifier: WidgetIdentifier { .shortcuts }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        ShortcutsView()
            .environment(manager)
    }

    func onActivate() {
        manager.start()
    }
}
