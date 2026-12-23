import SwiftUI

/// Mirror (Camera) widget -- live camera preview in the nook.
struct MirrorWidget: NookWidget {

    let camera: CameraManager

    var identifier: WidgetIdentifier { .mirror }
    var size: WidgetSize { .medium }

    func body(context: WidgetContext) -> some View {
        MirrorView()
            .environment(camera)
    }

    func onActivate() {
        camera.start()
    }

    func onDeactivate() {
        camera.stop()
    }
}
