import SwiftUI

struct CurrencyConverterWidget: NookWidget {

    let manager: CurrencyManager

    var identifier: WidgetIdentifier { .currencyConverter }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        CurrencyView().environment(manager)
    }

    func settingsView() -> some View {
        CurrencySettings(manager: manager)
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
