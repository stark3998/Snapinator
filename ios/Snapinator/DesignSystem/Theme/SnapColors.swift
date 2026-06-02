import SwiftUI

extension Color {
    static let snapYellow = Color(hex: "#FFFC00")
    static let snapDark   = Color(hex: "#1A1A1A")
    static let snapGhost  = Color(hex: "#F5F5F5")

    static let messageBubbleOutgoing = Color.snapYellow.opacity(0.9)
    static let messageBubbleIncoming = Color.white.opacity(0.18)

    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let int = UInt64(hex, radix: 16) ?? 0
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
