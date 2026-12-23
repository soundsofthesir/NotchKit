import SwiftUI

struct StocksTickerWidget: NookWidget {

    let manager: StocksManager

    var identifier: WidgetIdentifier { .stocksTicker }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        StocksView().environment(manager)
    }

    func settingsView() -> some View {
        StocksSettings(manager: manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        if let first = manager.quotes.first, first.price > 0 {
            HStack(spacing: 3) {
                Text(first.symbol)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(.white.opacity(0.4))
                Text(String(format: "%.1f%%", first.changePercent))
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(first.change >= 0 ? .green.opacity(0.7) : .red.opacity(0.7))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
