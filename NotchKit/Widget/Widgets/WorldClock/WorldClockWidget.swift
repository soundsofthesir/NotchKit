import SwiftUI

struct WorldClockWidget: NookWidget {

    let manager: WorldClockManager

    var identifier: WidgetIdentifier { .worldClock }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        WorldClockView().environment(manager)
    }

    func settingsView() -> some View {
        WorldClockSettings(manager: manager)
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
