import AuthenticationServices
import CryptoKit
import Foundation
import GoogleSignIn
import Observation

enum AuthState: Equatable {
    case loading
    case unauthenticated
    case authenticated(userID: String)
}

@MainActor
@Observable
final class AuthStore {
    private(set) var state: AuthState = .loading
    private(set) var currentUserID: String?

    private let jwtManager = JWTManager.shared
    private let keyStore = KeyStore.shared

    init() {
        Task { await checkExistingSession() }
    }

    func checkExistingSession() async {
        guard let token = try? await jwtManager.retrieveAccessToken() else {
            state = .unauthenticated
            return
        }
        if let userID = parseUserID(from: token) {
            currentUserID = userID
            state = .authenticated(userID: userID)
            if await !keyStore.hasIdentityKey() {
                try? await registerDeviceKey()
            }
        } else {
            state = .unauthenticated
        }
    }

    func signInWithApple() async throws {
        let provider = ASAuthorizationAppleIDProvider()
        let request = provider.createRequest()
        request.requestedScopes = [.fullName, .email]
        let result = try await performAppleAuth(request: request)
        guard let credential = result.credential as? ASAuthorizationAppleIDCredential,
              let identityToken = credential.identityToken,
              let idTokenString = String(data: identityToken, encoding: .utf8) else {
            throw AuthError.appleAuthFailed
        }
        try await exchangeWithB2C(idToken: idTokenString, provider: "apple")
    }

    func signInWithGoogle() async throws {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootVC = windowScene.windows.first?.rootViewController else {
            throw AuthError.noRootViewController
        }
        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootVC)
        guard let idToken = result.user.idToken?.tokenString else {
            throw AuthError.googleAuthFailed
        }
        try await exchangeWithB2C(idToken: idToken, provider: "google")
    }

    func signOut() async {
        await jwtManager.deleteAll()
        state = .unauthenticated
        currentUserID = nil
    }

    // MARK: - Private

    private func exchangeWithB2C(idToken: String, provider: String) async throws {
        let (accessToken, _) = try await B2CAuthProvider.shared.exchangeSocialToken(
            idToken: idToken, provider: provider
        )
        try await jwtManager.storeAccessToken(accessToken)
        guard let userID = parseUserID(from: accessToken) else { throw AuthError.invalidToken }
        currentUserID = userID
        state = .authenticated(userID: userID)
        try await registerDeviceKey()
    }

    private func registerDeviceKey() async throws {
        if await !keyStore.hasIdentityKey() {
            _ = try await keyStore.generateIdentityKeyPair()
        }
        let pubKeyData = try await keyStore.retrieveIdentityPublicKeyData()
        try await UserAPI.shared.registerKey(publicKeyData: pubKeyData)
    }

    private func parseUserID(from jwtString: String) -> String? {
        let parts = jwtString.split(separator: ".")
        guard parts.count == 3,
              let payloadData = Data(base64Encoded: String(parts[1]).paddedBase64),
              let claims = try? JSONSerialization.jsonObject(with: payloadData) as? [String: Any],
              let oid = claims["oid"] as? String else { return nil }
        return oid
    }

    private func performAppleAuth(request: ASAuthorizationAppleIDRequest) async throws -> ASAuthorization {
        try await withCheckedThrowingContinuation { continuation in
            let controller = ASAuthorizationController(authorizationRequests: [request])
            let delegate = AppleAuthDelegate(continuation: continuation)
            controller.delegate = delegate
            controller.performRequests()
            objc_setAssociatedObject(controller, "delegate", delegate, .OBJC_ASSOCIATION_RETAIN)
        }
    }
}

private final class AppleAuthDelegate: NSObject, ASAuthorizationControllerDelegate {
    let continuation: CheckedContinuation<ASAuthorization, Error>
    init(continuation: CheckedContinuation<ASAuthorization, Error>) {
        self.continuation = continuation
    }
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        continuation.resume(returning: authorization)
    }
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        continuation.resume(throwing: error)
    }
}

enum AuthError: Error {
    case appleAuthFailed
    case googleAuthFailed
    case invalidToken
    case noRootViewController
}

extension String {
    var paddedBase64: String {
        let rem = count % 4
        return rem == 0 ? self : self + String(repeating: "=", count: 4 - rem)
    }
}
