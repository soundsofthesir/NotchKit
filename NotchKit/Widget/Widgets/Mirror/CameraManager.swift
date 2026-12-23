import AVFoundation
import AppKit
import Observation
import os

/// Manages AVCaptureSession for the camera mirror widget.
@Observable
final class CameraManager: NSObject {

    var isRunning: Bool = false
    var isMirrored: Bool = true
    var previewLayer: AVCaptureVideoPreviewLayer?

    private var session: AVCaptureSession?

    // MARK: - Lifecycle

    func start() {
        guard !isRunning else { return }

        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            setupSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted { self?.setupSession() }
                }
            }
        default:
            Logger.widget.warning("Camera access denied")
        }
    }

    func stop() {
        session?.stopRunning()
        session = nil
        previewLayer = nil
        isRunning = false
        Logger.widget.info("Camera stopped")
    }

    func toggleMirror() {
        isMirrored.toggle()
        if let connection = previewLayer?.connection, connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = isMirrored
        }
    }

    // MARK: - Setup

    private func setupSession() {
        let captureSession = AVCaptureSession()
        captureSession.sessionPreset = .medium

        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else {
            Logger.widget.error("No camera device available")
            return
        }

        guard captureSession.canAddInput(input) else { return }
        captureSession.addInput(input)

        let layer = AVCaptureVideoPreviewLayer(session: captureSession)
        layer.videoGravity = .resizeAspectFill

        if let connection = layer.connection, connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = isMirrored
        }

        self.previewLayer = layer
        self.session = captureSession

        DispatchQueue.global(qos: .userInitiated).async {
            captureSession.startRunning()
            DispatchQueue.main.async { [weak self] in
                self?.isRunning = true
                Logger.widget.info("Camera started")
            }
        }
    }
}
