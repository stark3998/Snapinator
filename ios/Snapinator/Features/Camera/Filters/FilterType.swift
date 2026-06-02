import CoreImage

enum FilterType: String, CaseIterable {
    case none
    case vivid
    case noir
    case warm
    case cool

    var displayName: String {
        switch self {
        case .none:  return "Normal"
        case .vivid: return "Vivid"
        case .noir:  return "Noir"
        case .warm:  return "Warm"
        case .cool:  return "Cool"
        }
    }

    func apply(to image: CIImage) -> CIImage {
        switch self {
        case .none:
            return image
        case .vivid:
            return image.applyingFilter("CIVibrance", parameters: ["inputAmount": 1.5])
        case .noir:
            return image.applyingFilter("CIPhotoEffectNoir")
        case .warm:
            return image.applyingFilter("CITemperatureAndTint",
                parameters: ["inputNeutral": CIVector(x: 4000, y: 0)])
        case .cool:
            return image.applyingFilter("CITemperatureAndTint",
                parameters: ["inputNeutral": CIVector(x: 7500, y: 0)])
        }
    }
}
