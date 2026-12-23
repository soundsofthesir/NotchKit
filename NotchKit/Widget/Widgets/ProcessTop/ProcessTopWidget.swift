import SwiftUI

struct ProcessTopWidget: NookWidget {

    let manager: ProcessTopManager

    var identifier: WidgetIdentifier { .processTop }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        ProcessTopView().environment(manager)
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
