import SwiftUI
import AVFoundation

/// NSViewRepresentable that hosts an AVCaptureVideoPreviewLayer.
struct CameraPreviewView: NSViewRepresentable {

    let previewLayer: AVCaptureVideoPreviewLayer?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        if let layer = previewLayer {
            layer.frame = view.bounds
            view.layer?.addSublayer(layer)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let layer = previewLayer {
            layer.frame = nsView.bounds
        }
    }
}
