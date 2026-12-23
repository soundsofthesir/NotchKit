import SwiftUI

struct FocusModeWidget: NookWidget {

    let manager: FocusManager

    var identifier: WidgetIdentifier { .focusMode }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        FocusView().environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        if manager.currentFocus != "Off" {
            HStack(spacing: 3) {
                Image(systemName: "moon.fill")
                    .font(.system(size: 7))
                    .foregroundStyle(.purple.opacity(0.6))
                Text(manager.currentFocus)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
