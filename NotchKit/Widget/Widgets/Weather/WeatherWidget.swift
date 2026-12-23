import SwiftUI

struct WeatherWidget: NookWidget {

    let manager: WeatherManager

    var identifier: WidgetIdentifier { .weather }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        WeatherView()
            .environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        if let w = manager.current {
            HStack(spacing: 3) {
                Image(systemName: w.conditionIcon)
                    .font(.system(size: 8))
                    .symbolRenderingMode(.multicolor)
                Text("\(Int(w.temperature))°")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
