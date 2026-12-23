import SwiftUI

struct ColorPickerWidget: NookWidget {

    let manager: ColorPickerManager

    var identifier: WidgetIdentifier { .colorPicker }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        ColorPickerWidgetView().environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        if let last = manager.history.first {
            HStack(spacing: 3) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(red: Double(last.r)/255, green: Double(last.g)/255, blue: Double(last.b)/255))
                    .frame(width: 8, height: 8)
                Text(last.hex)
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
    }

    func onActivate() { manager.start() }
    func onDeactivate() { manager.stop() }
}
