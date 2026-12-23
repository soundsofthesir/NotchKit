import SwiftUI

/// USB-C Cable widget — reports what each Type-C port has negotiated and what
/// the attached cable's e-marker claims it can do.
struct USBCCableWidget: NookWidget {

    let manager: USBCCableManager

    var identifier: WidgetIdentifier { .usbCCable }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        USBCCableView()
            .environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        // Nothing plugged in is the normal state for a laptop, so stay silent
        // rather than parking a dead indicator next to the notch.
        if let port = manager.headlinePort {
            HStack(spacing: 3) {
                Image(systemName: port.linkClass.symbol)
                    .font(.system(size: 7))
                    .foregroundStyle(.white.opacity(0.5))

                if let power = port.power {
                    Text("\(power.watts)W")
                        .font(.system(size: 9, weight: .medium).monospacedDigit())
                        .foregroundStyle(.green.opacity(0.7))
                } else if port.linkClass.hasRate, port.linkClass != .powerOnly {
                    Text(port.linkClass.rate)
                        .font(.system(size: 9, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
