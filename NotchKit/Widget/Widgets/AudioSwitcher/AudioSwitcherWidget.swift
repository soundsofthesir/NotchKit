import SwiftUI

struct AudioSwitcherWidget: NookWidget {

    let manager: AudioSwitcherManager

    var identifier: WidgetIdentifier { .audioSwitcher }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        AudioSwitcherView().environment(manager)
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
