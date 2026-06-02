import Foundation
import Security

/// Stores and retrieves JWT tokens from the Keychain.
actor JWTManager {
    static let shared = JWTManager()

    private let service = "com.snapinator.jwt"

    func storeAccessToken(_ token: String) throws {
        try store(token, account: "access_token")
    }

    func storeRefreshToken(_ token: String) throws {
        try store(token, account: "refresh_token")
    }

    func retrieveAccessToken() throws -> String? {
        retrieve(account: "access_token")
    }

    func retrieveRefreshToken() throws -> String? {
        retrieve(account: "refresh_token")
    }

    func deleteAll() {
        delete(account: "access_token")
        delete(account: "refresh_token")
    }

    // MARK: - Private

    private func store(_ value: String, account: String) throws {
        guard let data = value.data(using: .utf8) else { return }
        delete(account: account)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        if status != errSecSuccess {
            throw CryptoError.keychainError(status)
        }
    }

    private func retrieve(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
