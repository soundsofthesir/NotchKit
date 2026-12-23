import SwiftUI

struct HomebrewWidget: NookWidget {

    let manager: HomebrewManager

    var identifier: WidgetIdentifier { .homebrew }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        HomebrewView().environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        let count = manager.packages.count
        if count > 0 {
            HStack(spacing: 3) {
                Image(systemName: "mug")
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.4))
                Text("\(count)")
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.orange.opacity(0.7))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
