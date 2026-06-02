import AVFoundation
import CoreImage
import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class CameraViewModel {
    var selectedFilter: FilterType = .none
    var flashMode: AVCaptureDevice.FlashMode = .off
    var filteredImage: CIImage?
    var isCapturing = false

    private let cameraSession = CameraSession()
    var captureSession: AVCaptureSession { cameraSession.captureSession }
    private var zoomScale: CGFloat = 1.0

    func startCamera() async {
        do {
            try await cameraSession.configure()
            await cameraSession.startRunning()
        } catch {
            print("[Camera] Failed to start: \(error)")
        }
    }

    func flipCamera() async {
        try? await cameraSession.flipCamera()
    }

    func toggleFlash() {
        flashMode = flashMode == .off ? .on : .off
    }

    func updateZoom(scale: CGFloat) {
        zoomScale = scale
        Task { await cameraSession.setZoom(factor: scale) }
    }

    func capture() async throws -> Data {
        isCapturing = true
        defer { isCapturing = false }
        return try await cameraSession.capturePhoto(flashMode: flashMode)
    }
}
