import SwiftUI

/// Quick Apps widget -- grid of app icons for one-click launching.
struct QuickAppsWidget: NookWidget {

    let manager: QuickAppsManager

    var identifier: WidgetIdentifier { .quickApps }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        QuickAppsView()
            .environment(manager)
    }

    func onActivate() {
        manager.start()
    }
}
