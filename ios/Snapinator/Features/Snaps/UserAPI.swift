import Foundation

actor UserAPI {
    static let shared = UserAPI()

    func registerKey(publicKeyData: Data) async throws {
        let deviceID = (UIDevice.current.identifierForVendor ?? UUID()).uuidString
        var request = URLRequest(url: Configuration.apiBaseURL.appendingPathComponent("/users/me/keys"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "device_id": deviceID,
            "public_key_p256": publicKeyData.base64EncodedString(),
            "signature": "",  // TODO: add ECDSA signature over key + timestamp
            "timestamp": ISO8601DateFormatter().string(from: Date()),
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        try await NetworkClient.shared.performVoid(request)
    }
}
