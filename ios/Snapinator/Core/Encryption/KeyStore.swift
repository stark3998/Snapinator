import CryptoKit
import Foundation
import Security

/// Manages the device's long-term P-256 identity key in the Secure Enclave.
actor KeyStore {
    static let shared = KeyStore()

    private let tag = "com.snapinator.identity.private"
    private let dbKeyTag = "com.snapinator.db.key"

    // MARK: - Identity Key (Secure Enclave)

    func generateIdentityKeyPair() throws -> SecKey {
        let access = SecAccessControlCreateWithFlags(
            kCFAllocatorDefault,
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            [.privateKeyUsage],
            nil
        )!

        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecPrivateKeyAttrs as String: [
                kSecAttrIsPermanent as String: true,
                kSecAttrApplicationTag as String: tag,
                kSecAttrAccessControl as String: access,
            ],
        ]

        var error: Unmanaged<CFError>?
        guard let privateKey = SecKeyCreateRandomKey(attributes as CFDictionary, &error) else {
            throw error!.takeRetainedValue()
        }
        return privateKey
    }

    func retrieveIdentityPrivateKey() throws -> SecKey {
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: tag,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecReturnRef as String: true,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess else {
            throw CryptoError.keyNotFound
        }
        return (item as! SecKey)
    }

    func retrieveIdentityPublicKeyData() throws -> Data {
        let privateKey = try retrieveIdentityPrivateKey()
        guard let pubKeyRef = SecKeyCopyPublicKey(privateKey) else {
            throw CryptoError.keyExportFailed
        }
        var error: Unmanaged<CFError>?
        guard let data = SecKeyCopyExternalRepresentation(pubKeyRef, &error) as Data? else {
            throw error!.takeRetainedValue()
        }
        return data
    }

    func hasIdentityKey() -> Bool {
        (try? retrieveIdentityPrivateKey()) != nil
    }

    // MARK: - Database Encryption Key (Keychain)

    func retrieveOrCreateDatabaseKey() throws -> String {
        let service = "com.snapinator.dbkey"
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String: true,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        if status == errSecSuccess, let data = item as? Data {
            return String(data: data, encoding: .utf8)!
        }

        // Generate a new 32-byte random key
        var keyBytes = [UInt8](repeating: 0, count: 32)
        SecRandomCopyBytes(kSecRandomDefault, 32, &keyBytes)
        let keyString = Data(keyBytes).base64EncodedString()
        let keyData = keyString.data(using: .utf8)!

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecValueData as String: keyData,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        SecItemAdd(addQuery as CFDictionary, nil)
        return keyString
    }

    // MARK: - Conversation Session Keys (Keychain)

    func storeConversationKey(_ key: SymmetricKey, conversationID: String) throws {
        let service = "com.snapinator.convkey.\(conversationID)"
        let keyData = key.withUnsafeBytes { Data($0) }

        let deleteQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecValueData as String: keyData,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        if status != errSecSuccess {
            throw CryptoError.keychainError(status)
        }
    }

    func retrieveConversationKey(conversationID: String) throws -> SymmetricKey? {
        let service = "com.snapinator.convkey.\(conversationID)"
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String: true,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }
        return SymmetricKey(data: data)
    }
}

enum CryptoError: Error {
    case keyNotFound
    case keyExportFailed
    case keychainError(OSStatus)
    case encryptionFailed
    case decryptionFailed
    case invalidPublicKey
}
