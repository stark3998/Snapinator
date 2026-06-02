import SwiftUI

enum SnapButtonStyle {
    case primary    // #FFFC00 yellow fill
    case glass      // iOS 26 Liquid Glass (replaces secondary)
    case ghost      // outline only
}
// Keep backward-compatibility alias
extension SnapButtonStyle {
    static let secondary: SnapButtonStyle = .glass
}

struct SnapButton: View {
    let title: String
    let icon: String?
    let style: SnapButtonStyle
    let action: () async -> Void

    init(title: String, icon: String? = nil, style: SnapButtonStyle = .primary, action: @escaping () async -> Void) {
        self.title = title
        self.icon = icon
        self.style = style
        self.action = action
    }

    @State private var isLoading = false

    var body: some View {
        Button {
            Task {
                isLoading = true
                await action()
                isLoading = false
            }
        } label: {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView().tint(foregroundColor)
                } else {
                    if let icon {
                        Image(systemName: icon)
                    }
                    Text(title)
                        .fontWeight(.semibold)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(backgroundColor)
            .foregroundStyle(foregroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(borderColor, lineWidth: style == .ghost ? 1.5 : 0)
            )
        }
        .disabled(isLoading)
        .animation(.easeInOut(duration: 0.15), value: isLoading)
    }

    private var backgroundColor: Color {
        switch style {
        case .primary: return .snapYellow
        case .secondary: return .white.opacity(0.12)
        case .ghost: return .clear
        }
    }

    private var foregroundColor: Color {
        switch style {
        case .primary: return .snapDark
        case .secondary, .ghost: return .white
        }
    }

    private var borderColor: Color {
        style == .ghost ? .white.opacity(0.4) : .clear
    }
}
