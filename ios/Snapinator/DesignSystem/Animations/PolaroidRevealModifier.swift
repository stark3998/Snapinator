import SwiftUI

/// Applies a "film developing" reveal — starts blurred and desaturated, clears over 0.7s.
struct PolaroidRevealModifier: ViewModifier {
    @State private var revealed = false

    func body(content: Content) -> some View {
        content
            .blur(radius: revealed ? 0 : 18)
            .saturation(revealed ? 1.0 : 0.0)
            .brightness(revealed ? 0 : 0.06)
            .animation(.easeOut(duration: 0.65), value: revealed)
            .onAppear {
                // Brief delay so user sees the starting state
                Task {
                    try? await Task.sleep(for: .milliseconds(120))
                    revealed = true
                }
            }
    }
}

extension View {
    func polaroidReveal() -> some View {
        modifier(PolaroidRevealModifier())
    }
}
