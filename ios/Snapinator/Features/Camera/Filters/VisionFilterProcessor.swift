import AVFoundation
import CoreImage
import Metal
import UIKit

// Metal device and CIContext are expensive to create — build once and share.
private enum MetalRenderer {
    static let device: MTLDevice? = MTLCreateSystemDefaultDevice()
    static let ciContext: CIContext = {
        if let device {
            return CIContext(mtlDevice: device, options: [.workingColorSpace: NSNull()])
        }
        return CIContext()
    }()
}

struct FilteredPreviewView: UIViewRepresentable {
    let viewModel: CameraViewModel

    func makeUIView(context: Context) -> FilterPreviewUIView {
        FilterPreviewUIView()
    }

    func updateUIView(_ uiView: FilterPreviewUIView, context: Context) {
        uiView.ciContext = MetalRenderer.ciContext
        uiView.image = viewModel.filteredImage
    }
}

final class FilterPreviewUIView: UIView {
    var ciContext: CIContext = MetalRenderer.ciContext
    var image: CIImage? {
        didSet { setNeedsDisplay() }
    }

    override func draw(_ rect: CGRect) {
        guard let image,
              let cgImage = ciContext.createCGImage(image, from: image.extent) else { return }
        UIImage(cgImage: cgImage).draw(in: rect)
    }
}
