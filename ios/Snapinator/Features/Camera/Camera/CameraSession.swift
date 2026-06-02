import AVFoundation
import UIKit

actor CameraSession {
    private(set) var captureSession = AVCaptureSession()
    private var currentDevice: AVCaptureDevice?
    private var photoOutput = AVCapturePhotoOutput()
    private var videoOutput = AVCaptureVideoDataOutput()
    var videoOutputDelegate: AVCaptureVideoDataOutputSampleBufferDelegate? {
        didSet {
            videoOutput.setSampleBufferDelegate(videoOutputDelegate, queue: DispatchQueue(label: "com.snapinator.videoqueue"))
        }
    }

    func configure() async throws {
        captureSession.beginConfiguration()
        defer { captureSession.commitConfiguration() }

        captureSession.sessionPreset = .photo

        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(for: .video)
        guard let device else { throw CameraError.noDevice }
        currentDevice = device

        let input = try AVCaptureDeviceInput(device: device)
        if captureSession.canAddInput(input) { captureSession.addInput(input) }

        if captureSession.canAddOutput(photoOutput) { captureSession.addOutput(photoOutput) }
        if captureSession.canAddOutput(videoOutput) { captureSession.addOutput(videoOutput) }

        photoOutput.maxPhotoQualityPrioritization = .quality
    }

    func startRunning() {
        if !captureSession.isRunning { captureSession.startRunning() }
    }

    func stopRunning() {
        if captureSession.isRunning { captureSession.stopRunning() }
    }

    func flipCamera() async throws {
        let currentPosition = currentDevice?.position ?? .back
        let newPosition: AVCaptureDevice.Position = currentPosition == .back ? .front : .back
        guard let newDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: newPosition) else { return }

        captureSession.beginConfiguration()
        defer { captureSession.commitConfiguration() }

        captureSession.inputs.forEach { captureSession.removeInput($0) }
        let input = try AVCaptureDeviceInput(device: newDevice)
        if captureSession.canAddInput(input) { captureSession.addInput(input) }
        currentDevice = newDevice
    }

    func setFlash(_ mode: AVCaptureDevice.FlashMode) {
        // Stored for use during capture
    }

    func setZoom(factor: CGFloat) {
        guard let device = currentDevice else { return }
        try? device.lockForConfiguration()
        device.videoZoomFactor = max(1.0, min(factor, device.activeFormat.videoMaxZoomFactor))
        device.unlockForConfiguration()
    }

    func capturePhoto(flashMode: AVCaptureDevice.FlashMode) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            let settings = AVCapturePhotoSettings()
            settings.flashMode = flashMode
            let delegate = PhotoCaptureDelegate(continuation: continuation)
            photoOutput.capturePhoto(with: settings, delegate: delegate)
            // Keep delegate alive during capture
            objc_setAssociatedObject(photoOutput, "\(UUID())", delegate, .OBJC_ASSOCIATION_RETAIN)
        }
    }
}

enum CameraError: Error {
    case noDevice
    case captureFailed
}

private final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    let continuation: CheckedContinuation<Data, Error>
    init(continuation: CheckedContinuation<Data, Error>) { self.continuation = continuation }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error { continuation.resume(throwing: error); return }
        guard let data = photo.fileDataRepresentation() else {
            continuation.resume(throwing: CameraError.captureFailed)
            return
        }
        continuation.resume(returning: data)
    }
}
