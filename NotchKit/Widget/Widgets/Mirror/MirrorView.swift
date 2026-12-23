import SwiftUI

/// Camera mirror widget view.
struct MirrorView: View {

    @Environment(CameraManager.self) private var camera

    var body: some View {
        ZStack {
            if camera.isRunning, let layer = camera.previewLayer {
                CameraPreviewView(previewLayer: layer)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                // Mirror toggle overlay
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button(action: { camera.toggleMirror() }) {
                            Image(systemName: camera.isMirrored ? "arrow.left.and.right.righttriangle.left.righttriangle.right.fill" : "arrow.left.and.right.righttriangle.left.righttriangle.right")
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.7))
                                .padding(6)
                                .background(Circle().fill(.black.opacity(0.4)))
                        }
                        .buttonStyle(.plain)
                        .padding(8)
                    }
                }
            } else {
                noCameraView
            }
        }
        .padding(4)
    }

    @ViewBuilder
    private var noCameraView: some View {
        VStack(spacing: 6) {
            Image(systemName: "camera.fill")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text("No camera")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
