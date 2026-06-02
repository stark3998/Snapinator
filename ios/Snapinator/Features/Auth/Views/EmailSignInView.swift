import SwiftUI

struct EmailSignInView: View {
    @Environment(AuthStore.self) var authStore
    @Environment(\.dismiss) var dismiss
    @State private var isLoading = false
    @State private var error: String?

    var body: some View {
        ZStack {
            Color.snapDark.ignoresSafeArea()

            VStack(spacing: 24) {
                Text("Sign in with Email")
                    .font(.title2.bold())
                    .foregroundStyle(.white)

                Text("You'll be redirected to sign in via our secure portal.")
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .font(.subheadline)

                SnapButton(title: "Continue", icon: "envelope.fill", style: .primary) {
                    await signIn()
                }
                .padding(.top, 16)
            }
            .padding(32)
        }
        .overlay {
            if isLoading {
                Color.black.opacity(0.4).ignoresSafeArea()
                ProgressView().tint(.white)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func signIn() async {
        isLoading = true
        error = nil
        do {
            let (accessToken, refreshToken) = try await B2CAuthProvider.shared.signIn()
            try await JWTManager.shared.storeAccessToken(accessToken)
            try await JWTManager.shared.storeRefreshToken(refreshToken)
            await authStore.checkExistingSession()
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }
}
