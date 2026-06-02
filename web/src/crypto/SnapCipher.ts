/**
 * Web Crypto E2E encryption — mirrors iOS SnapCipher.
 * Uses P-256 ECDH + HKDF-SHA256 + AES-GCM (same algorithm family as iOS).
 */

const HKDF_SALT = new TextEncoder().encode('snapinator-snap-v1')
const HKDF_INFO = new TextEncoder().encode('snap-encryption')

export interface EncryptedSnapPackage {
  ephemeralPublicKeyB64: string  // raw P-256 public key, base64
  ciphertextB64: string           // AES-GCM nonce||ciphertext||tag, base64
}

export async function encryptSnap(
  imageData: ArrayBuffer,
  recipientPublicKeyRaw: ArrayBuffer
): Promise<EncryptedSnapPackage> {
  // Import recipient public key
  const recipientKey = await crypto.subtle.importKey(
    'raw', recipientPublicKeyRaw,
    { name: 'ECDH', namedCurve: 'P-256' },
    false, []
  )

  // Generate ephemeral key pair
  const ephemeral = await crypto.subtle.generateKey(
    { name: 'ECDH', namedCurve: 'P-256' }, true, ['deriveBits']
  )

  // ECDH → raw shared secret
  const sharedBits = await crypto.subtle.deriveBits(
    { name: 'ECDH', public: recipientKey },
    ephemeral.privateKey,
    256
  )

  // HKDF → AES key
  const hkdfKey = await crypto.subtle.importKey('raw', sharedBits, 'HKDF', false, ['deriveKey'])
  const aesKey = await crypto.subtle.deriveKey(
    { name: 'HKDF', hash: 'SHA-256', salt: HKDF_SALT, info: HKDF_INFO },
    hkdfKey,
    { name: 'AES-GCM', length: 256 },
    false, ['encrypt']
  )

  // AES-GCM encrypt
  const iv = crypto.getRandomValues(new Uint8Array(12))
  const ciphertext = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, aesKey, imageData)

  // Combine iv + ciphertext
  const combined = new Uint8Array(iv.length + ciphertext.byteLength)
  combined.set(iv, 0)
  combined.set(new Uint8Array(ciphertext), iv.length)

  // Export ephemeral public key
  const ephemeralPublicRaw = await crypto.subtle.exportKey('raw', ephemeral.publicKey)

  return {
    ephemeralPublicKeyB64: arrayToBase64(ephemeralPublicRaw),
    ciphertextB64: arrayToBase64(combined.buffer),
  }
}

export async function decryptSnap(
  pkg: EncryptedSnapPackage,
  identityPrivateKey: CryptoKey
): Promise<ArrayBuffer> {
  const ephemeralPublicRaw = base64ToArray(pkg.ephemeralPublicKeyB64)
  const combined = base64ToArray(pkg.ciphertextB64)

  const ephemeralPublicKey = await crypto.subtle.importKey(
    'raw', ephemeralPublicRaw,
    { name: 'ECDH', namedCurve: 'P-256' },
    false, []
  )

  const sharedBits = await crypto.subtle.deriveBits(
    { name: 'ECDH', public: ephemeralPublicKey },
    identityPrivateKey,
    256
  )

  const hkdfKey = await crypto.subtle.importKey('raw', sharedBits, 'HKDF', false, ['deriveKey'])
  const aesKey = await crypto.subtle.deriveKey(
    { name: 'HKDF', hash: 'SHA-256', salt: HKDF_SALT, info: HKDF_INFO },
    hkdfKey,
    { name: 'AES-GCM', length: 256 },
    false, ['decrypt']
  )

  const iv = combined.slice(0, 12)
  const ciphertext = combined.slice(12)

  return crypto.subtle.decrypt({ name: 'AES-GCM', iv }, aesKey, ciphertext)
}

// Helpers
function arrayToBase64(buffer: ArrayBuffer): string {
  return btoa(String.fromCharCode(...new Uint8Array(buffer)))
}

function base64ToArray(b64: string): Uint8Array {
  return Uint8Array.from(atob(b64), c => c.charCodeAt(0))
}
