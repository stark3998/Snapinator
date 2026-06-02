/**
 * Web Crypto API-based key storage using IndexedDB.
 * Mirrors iOS KeyStore actor — P-256 ECDH, non-extractable private key.
 */

const DB_NAME = 'snapinator-keys'
const STORE_NAME = 'keys'
const IDENTITY_KEY = 'identity_key_pair'

async function openDB(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(DB_NAME, 1)
    request.onupgradeneeded = () => {
      request.result.createObjectStore(STORE_NAME)
    }
    request.onsuccess = () => resolve(request.result)
    request.onerror = () => reject(request.error)
  })
}

async function idbGet<T>(key: string): Promise<T | undefined> {
  const db = await openDB()
  return new Promise((resolve, reject) => {
    const tx = db.transaction(STORE_NAME, 'readonly')
    const req = tx.objectStore(STORE_NAME).get(key)
    req.onsuccess = () => resolve(req.result as T)
    req.onerror = () => reject(req.error)
  })
}

async function idbSet(key: string, value: unknown): Promise<void> {
  const db = await openDB()
  return new Promise((resolve, reject) => {
    const tx = db.transaction(STORE_NAME, 'readwrite')
    tx.objectStore(STORE_NAME).put(value, key)
    tx.oncomplete = () => resolve()
    tx.onerror = () => reject(tx.error)
  })
}

export interface KeyPair {
  publicKey: CryptoKey
  privateKey: CryptoKey
}

const ECDH_PARAMS: EcKeyGenParams = { name: 'ECDH', namedCurve: 'P-256' }

export async function getOrCreateIdentityKeyPair(): Promise<KeyPair> {
  const existing = await idbGet<CryptoKeyPair>(IDENTITY_KEY)
  if (existing) {
    return { publicKey: existing.publicKey, privateKey: existing.privateKey }
  }

  const keyPair = await crypto.subtle.generateKey(ECDH_PARAMS, false, ['deriveKey', 'deriveBits'])
  await idbSet(IDENTITY_KEY, keyPair)
  return keyPair
}

export async function exportPublicKey(publicKey: CryptoKey): Promise<string> {
  const raw = await crypto.subtle.exportKey('raw', publicKey)
  return btoa(String.fromCharCode(...new Uint8Array(raw)))
}

export async function storeConversationKey(conversationId: string, key: CryptoKey): Promise<void> {
  await idbSet(`conv_key_${conversationId}`, key)
}

export async function getConversationKey(conversationId: string): Promise<CryptoKey | undefined> {
  return idbGet<CryptoKey>(`conv_key_${conversationId}`)
}
