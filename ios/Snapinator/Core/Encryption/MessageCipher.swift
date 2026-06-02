import CryptoKit
import Foundation

struct EncryptedMessage {
    let ciphertextB64: String
    let ivB64: String
    let encryptedAESKeyRecipientB64: String
    let senderEphemeralPubB64: String
}

struct MessageCipher {

    static func encrypt(
        text: String,
        conversationID: String,
        recipientPublicKeyData: Data
    ) async throws -> EncryptedMessage {
        // Retrieve or derive session key
        let sessionKey: SymmetricKey
        if let existing = try await KeyStore.shared.retrieveConversationKey(conversationID: conversationID) {
            sessionKey = existing
        } else {
            sessionKey = SymmetricKey(size: .bits256)
            try await KeyStore.shared.storeConversationKey(sessionKey, conversationID: conversationID)
        }

        // AES-GCM encrypt text
        let plaintext = text.data(using: .utf8)!
        let sealed = try AES.GCM.seal(plaintext, using: sessionKey)

        // Wrap session key for recipient: ECDH ephemeral + encrypt key
        let recipientPubKey = try P256.KeyAgreement.PublicKey(x963Representation: recipientPublicKeyData)
        let ephemeral = P256.KeyAgreement.PrivateKey()
        let shared = try ephemeral.sharedSecretFromKeyAgreement(with: recipientPubKey)
        let wrappingKey = shared.hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: "snapinator-msg-v1".data(using: .utf8)!,
            sharedInfo: "key-wrap".data(using: .utf8)!,
            outputByteCount: 32
        )

        let keyData = sessionKey.withUnsafeBytes { Data($0) }
        let wrappedKey = try AES.GCM.seal(keyData, using: wrappingKey)

        return EncryptedMessage(
            ciphertextB64: sealed.combined!.base64EncodedString(),
            ivB64: Data(sealed.nonce).base64EncodedString(),
            encryptedAESKeyRecipientB64: wrappedKey.combined!.base64EncodedString(),
            senderEphemeralPubB64: ephemeral.publicKey.x963Representation.base64EncodedString()
        )
    }

    static func decrypt(
        encrypted: EncryptedMessage,
        conversationID: String,
        identityPrivateKey: SecKey
    ) throws -> String {
        // Unwrap session key using SE ECDH
        guard
            let ephemeralPubData = Data(base64Encoded: encrypted.senderEphemeralPubB64),
            let wrappedKeyData = Data(base64Encoded: encrypted.encryptedAESKeyRecipientB64),
            let ciphertextData = Data(base64Encoded: encrypted.ciphertextB64)
        else {
            throw CryptoError.decryptionFailed
        }

        let ephemeralPubKey = try P256.KeyAgreement.PublicKey(x963Representation: ephemeralPubData)

        var cfError: Unmanaged<CFError>?
        let params: [String: Any] = [
            SecKeyKeyExchangeParameter.requestedSize.rawValue: 32,
            SecKeyKeyExchangeParameter.sharedInfo.rawValue: "key-wrap".data(using: .utf8)!,
        ]

        guard let derivedKeyData = SecKeyCopyKeyExchangeResult(
            identityPrivateKey,
            .ecdhKeyExchangeStandardX963SHA256,
            ephemeralPubKey.x963Representation as CFData,
            params as CFDictionary,
            &cfError
        ) as Data? else {
            throw cfError!.takeRetainedValue()
        }

        let wrappingKey = SymmetricKey(data: derivedKeyData)
        let wrappedBox = try AES.GCM.SealedBox(combined: wrappedKeyData)
        let sessionKeyData = try AES.GCM.open(wrappedBox, using: wrappingKey)
        let sessionKey = SymmetricKey(data: sessionKeyData)

        let sealedBox = try AES.GCM.SealedBox(combined: ciphertextData)
        let plaintext = try AES.GCM.open(sealedBox, using: sessionKey)

        guard let text = String(data: plaintext, encoding: .utf8) else {
            throw CryptoError.decryptionFailed
        }
        return text
    }
}
