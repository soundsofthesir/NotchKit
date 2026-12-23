import SwiftUI

/// File Tray widget -- drag-and-drop file staging area with AirDrop support.
struct FileTrayWidget: NookWidget {

    let manager: TrayManager

    var identifier: WidgetIdentifier { .fileTray }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        TrayView()
            .environment(manager)
    }

    func liveActivityView(context: WidgetContext) -> some View {
        if !manager.isEmpty {
            HStack(spacing: 4) {
                Image(systemName: "tray.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.5))
                Text("\(manager.fileCount)")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }
}
