import CryptoKit
import Foundation
import Security

struct EncryptedSnapPackage {
    let ephemeralPublicKeyData: Data  // P-256 X9.63 uncompressed
    let ciphertext: Data              // AES-GCM combined (nonce || ciphertext || tag)
}

struct SnapCipher {

    // MARK: - Encrypt (sender side)

    static func encrypt(
        imageData: Data,
        recipientPublicKeyData: Data
    ) throws -> EncryptedSnapPackage {
        // Parse recipient's P-256 public key
        let recipientPublicKey = try P256.KeyAgreement.PublicKey(x963Representation: recipientPublicKeyData)

        // Generate ephemeral key pair (in-memory — never persisted)
        let ephemeral = P256.KeyAgreement.PrivateKey()

        // ECDH
        let sharedSecret = try ephemeral.sharedSecretFromKeyAgreement(with: recipientPublicKey)

        // HKDF-SHA256 → 256-bit AES key
        let symmetricKey = sharedSecret.hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: "snapinator-snap-v1".data(using: .utf8)!,
            sharedInfo: "snap-encryption".data(using: .utf8)!,
            outputByteCount: 32
        )

        // AES-GCM encrypt
        let sealed = try AES.GCM.seal(imageData, using: symmetricKey)

        return EncryptedSnapPackage(
            ephemeralPublicKeyData: ephemeral.publicKey.x963Representation,
            ciphertext: sealed.combined!
        )
        // ephemeral goes out of scope — deinit'd
    }

    // MARK: - Decrypt (recipient side, Secure Enclave)

    static func decrypt(
        package: EncryptedSnapPackage,
        identityPrivateKey: SecKey
    ) throws -> Data {
        // Parse sender's ephemeral public key
        let ephemeralPublicKey = try P256.KeyAgreement.PublicKey(
            x963Representation: package.ephemeralPublicKeyData
        )

        // ECDH via Secure Enclave — private key never leaves SE
        var cfError: Unmanaged<CFError>?
        let params: [String: Any] = [
            SecKeyKeyExchangeParameter.requestedSize.rawValue: 32,
            SecKeyKeyExchangeParameter.sharedInfo.rawValue: "snap-encryption".data(using: .utf8)!,
        ]

        guard let derivedKeyData = SecKeyCopyKeyExchangeResult(
            identityPrivateKey,
            .ecdhKeyExchangeStandardX963SHA256,
            ephemeralPublicKey.x963Representation as CFData,
            params as CFDictionary,
            &cfError
        ) as Data? else {
            throw cfError!.takeRetainedValue()
        }

        let symmetricKey = SymmetricKey(data: derivedKeyData)
        let sealedBox = try AES.GCM.SealedBox(combined: package.ciphertext)
        return try AES.GCM.open(sealedBox, using: symmetricKey)
    }
}
