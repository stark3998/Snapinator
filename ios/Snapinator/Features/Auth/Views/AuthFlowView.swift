import SwiftUI

struct AuthFlowView: View {
    @Environment(AuthStore.self) var authStore
    @State private var isLoading = false
    @State private var error: String?
    @State private var phase: Float = 0

    var body: some View {
        ZStack {
            // Animated dark gold MeshGradient
            TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
                let t = Float(timeline.date.timeIntervalSinceReferenceDate)
                MeshGradient(
                    width: 3,
                    height: 3,
                    points: [
                        [0.0, 0.0], [0.5, 0.0], [1.0, 0.0],
                        [0.0, 0.5 + 0.07 * sin(t * 0.7)],
                        [0.5 + 0.1 * cos(t * 0.5), 0.5],
                        [1.0, 0.5 + 0.07 * sin(t * 0.9)],
                        [0.0, 1.0], [0.5, 1.0], [1.0, 1.0],
                    ],
                    colors: [
                        .black, Color(hex: "#0D0B00"), .black,
                        Color(hex: "#1A1400"), Color(hex: "#2A2100"), Color(hex: "#1A1400"),
                        .black, Color(hex: "#0D0B00"), .black,
                    ]
                )
                .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                Spacer()

                // Logo
                VStack(spacing: 12) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(Color.snapYellow)
                        .symbolEffect(.breathe)

                    Text("Snapinator")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("End-to-end encrypted")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.45))
                }

                Spacer()

                // Sign-in buttons — iOS 26 glass treatment
                VStack(spacing: 14) {
                    signInButton(
                        title: "Continue with Apple",
                        icon: "apple.logo",
                        action: { try await authStore.signInWithApple() }
                    )

                    signInButton(
                        title: "Continue with Google",
                        icon: "g.circle",
                        action: { try await authStore.signInWithGoogle() }
                    )

                    NavigationLink {
                        EmailSignInView()
                    } label: {
                        Text("Sign in with email")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.55))
                            .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 56)

                if let error {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                        .padding(.bottom, 16)
                }
            }
        }
        .overlay {
            if isLoading {
                ZStack {
                    Color.black.opacity(0.45).ignoresSafeArea()
                    ProgressView().tint(.white).scaleEffect(1.4)
                }
            }
        }
    }

    private func signInButton(title: String, icon: String, action: @escaping () async throws -> Void) -> some View {
        Button {
            Task {
                isLoading = true
                error = nil
                do { try await action() }
                catch { self.error = error.localizedDescription }
                isLoading = false
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.body.bold())
                Text(title)
                    .font(.body.bold())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .foregroundStyle(.white)
            // iOS 26 Liquid Glass button
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
