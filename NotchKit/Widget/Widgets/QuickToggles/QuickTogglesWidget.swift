import SwiftUI

struct QuickTogglesWidget: NookWidget {

    let manager: QuickTogglesManager

    var identifier: WidgetIdentifier { .quickToggles }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        QuickTogglesView()
            .environment(manager)
    }

    func settingsView() -> some View {
        QuickTogglesSettings()
            .environment(manager)
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
