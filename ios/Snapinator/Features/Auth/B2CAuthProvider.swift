import AuthenticationServices
import CryptoKit
import Foundation

/// Implements Azure AD B2C PKCE flow via ASWebAuthenticationSession.
actor B2CAuthProvider {
    static let shared = B2CAuthProvider()

    func signIn() async throws -> (accessToken: String, refreshToken: String) {
        let codeVerifier = generateCodeVerifier()
        let codeChallenge = generateCodeChallenge(verifier: codeVerifier)

        var components = URLComponents(url: Configuration.b2cAuthorizeURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: Configuration.b2cClientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: Configuration.redirectURI),
            URLQueryItem(name: "scope", value: Configuration.scopes),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "response_mode", value: "query"),
        ]

        let authURL = components.url!
        let code = try await performWebAuth(authURL: authURL)
        return try await exchangeCodeForTokens(code: code, codeVerifier: codeVerifier)
    }

    func exchangeSocialToken(idToken: String, provider: String) async throws -> (accessToken: String, refreshToken: String) {
        // For MVP: direct PKCE sign-in flow (social login redirects through B2C)
        // Social-specific B2C policies would be configured server-side
        return try await signIn()
    }

    func refresh(refreshToken: String) async throws -> String {
        var request = URLRequest(url: Configuration.b2cTokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = [
            "client_id": Configuration.b2cClientID,
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "scope": Configuration.scopes,
        ].map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!)" }
         .joined(separator: "&")
        request.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let accessToken = json?["access_token"] as? String else {
            throw AuthError.invalidToken
        }
        return accessToken
    }

    // MARK: - Private

    private func performWebAuth(authURL: URL) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: authURL,
                callbackURLScheme: "snapinator"
            ) { callbackURL, error in
                if let error { continuation.resume(throwing: error); return }
                guard let code = URLComponents(url: callbackURL!, resolvingAgainstBaseURL: false)?
                        .queryItems?.first(where: { $0.name == "code" })?.value else {
                    continuation.resume(throwing: AuthError.invalidToken)
                    return
                }
                continuation.resume(returning: code)
            }
            session.prefersEphemeralWebBrowserSession = true
            session.start()
        }
    }

    private func exchangeCodeForTokens(code: String, codeVerifier: String) async throws -> (String, String) {
        var request = URLRequest(url: Configuration.b2cTokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = [
            "client_id": Configuration.b2cClientID,
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Configuration.redirectURI,
            "code_verifier": codeVerifier,
        ].map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!)" }
         .joined(separator: "&")
        request.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let access = json?["access_token"] as? String else { throw AuthError.invalidToken }
        let refresh = json?["refresh_token"] as? String ?? ""
        return (access, refresh)
    }

    private func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        SecRandomCopyBytes(kSecRandomDefault, 32, &bytes)
        return Data(bytes).base64URLEncoded()
    }

    private func generateCodeChallenge(verifier: String) -> String {
        let data = verifier.data(using: .utf8)!
        let digest = SHA256.hash(data: data)
        return Data(digest).base64URLEncoded()
    }
}

extension Data {
    func base64URLEncoded() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
