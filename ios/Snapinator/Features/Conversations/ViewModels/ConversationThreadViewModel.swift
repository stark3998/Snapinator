import Foundation
import Observation
import Security

@MainActor
@Observable
final class ConversationThreadViewModel {
    private(set) var messages: [LocalMessage] = []
    var backgroundImageData: Data?
    private(set) var isTyping = false   // remote peer is typing

    let conversationID: String
    let participantName: String
    private let participantID: String

    private let wsManager = WebSocketManager.shared
    private let networkClient = NetworkClient.shared
    private let keyStore = KeyStore.shared

    private var listenerTask: Task<Void, Never>?

    init(conversationID: String, participantName: String, participantID: String) {
        self.conversationID = conversationID
        self.participantName = participantName
        self.participantID = participantID
    }

    func onAppear() async {
        listenerTask = Task { await listenForWSEvents() }
    }

    func sendMessage(_ text: String) async {
        guard let recipientKey = await fetchRecipientPublicKey() else { return }

        let optimistic = LocalMessage(
            id: UUID().uuidString,
            conversationID: conversationID,
            content: .text(text),
            isOutgoing: true,
            status: .sending,
            timestamp: Date()
        )
        messages.append(optimistic)

        do {
            let encrypted = try await encryptOffMain(text: text, recipientKey: recipientKey)

            var request = URLRequest(url: Configuration.apiBaseURL.appendingPathComponent("/messages"))
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let body: [String: Any] = [
                "conversation_id": conversationID,
                "message_id": optimistic.id,
                "ciphertext_b64": encrypted.ciphertextB64,
                "encrypted_aes_key_recipient": encrypted.encryptedAESKeyRecipientB64,
                "sender_ephemeral_pub": encrypted.senderEphemeralPubB64,
                "iv_b64": encrypted.ivB64,
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            try await networkClient.performVoid(request)
            updateStatus(of: optimistic.id, to: .sent)
        } catch {
            updateStatus(of: optimistic.id, to: .failed)
        }
    }

    func clearBackground() {
        backgroundImageData = nil
    }

    // MARK: - Private

    // Encryption is CPU-bound — run on a background executor, not the main actor
    private nonisolated func encryptOffMain(text: String, recipientKey: Data) async throws -> EncryptedMessage {
        try await Task.detached(priority: .userInitiated) {
            try await MessageCipher.encrypt(
                text: text,
                conversationID: "",  // session key keyed by conv ID — see MessageCipher
                recipientPublicKeyData: recipientKey
            )
        }.value
    }

    private func listenForWSEvents() async {
        for await event in wsManager.messages {
            guard let type = event["type"] as? String,
                  let payload = event["payload"] as? [String: Any],
                  (payload["conversation_id"] as? String) == conversationID else { continue }

            switch type {
            case "message.new":
                await handleIncomingTextMessage(payload)
            case "snap.new":
                handleIncomingSnap(payload)
            case "user.typing":
                withAnimation(.easeInOut(duration: 0.2)) { isTyping = true }
            case "user.stopped_typing":
                withAnimation(.easeInOut(duration: 0.2)) { isTyping = false }
            default: break
            }
        }
    }

    private func handleIncomingTextMessage(_ payload: [String: Any]) async {
        guard
            let msgID = payload["message_id"] as? String,
            let ciphertext = payload["ciphertext_b64"] as? String,
            let encKey = payload["encrypted_aes_key_recipient"] as? String,
            let ephPub = payload["sender_ephemeral_pub"] as? String,
            let iv = payload["iv_b64"] as? String,
            let privKey = try? await keyStore.retrieveIdentityPrivateKey()
        else { return }

        let encrypted = EncryptedMessage(
            ciphertextB64: ciphertext,
            ivB64: iv,
            encryptedAESKeyRecipientB64: encKey,
            senderEphemeralPubB64: ephPub
        )

        // Decrypt off main actor
        guard let plaintext = await Task.detached(priority: .userInitiated) {
            try? MessageCipher.decrypt(
                encrypted: encrypted,
                conversationID: "",
                identityPrivateKey: privKey
            )
        }.value else { return }

        let msg = LocalMessage(
            id: msgID,
            conversationID: conversationID,
            content: .text(plaintext),
            isOutgoing: false,
            status: .delivered,
            timestamp: Date()
        )
        if !messages.contains(where: { $0.id == msgID }) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                messages.append(msg)
            }
        }
    }

    private func handleIncomingSnap(_ payload: [String: Any]) {
        guard let msgID = payload["message_id"] as? String else { return }
        let msg = LocalMessage(
            id: msgID,
            conversationID: conversationID,
            content: .snap(msgID),
            isOutgoing: false,
            status: .delivered,
            timestamp: Date()
        )
        if !messages.contains(where: { $0.id == msgID }) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                messages.append(msg)
            }
        }
    }

    private func updateStatus(of messageID: String, to status: MessageStatus) {
        if let idx = messages.firstIndex(where: { $0.id == messageID }) {
            withAnimation(.easeInOut(duration: 0.2)) {
                messages[idx].status = status
            }
        }
    }

    private func fetchRecipientPublicKey() async -> Data? {
        let url = Configuration.apiBaseURL.appendingPathComponent("/users/\(participantID)/keys")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        guard let bundles: [[String: Any]] = try? await networkClient.perform(request),
              let first = bundles.first,
              let pubKeyB64 = first["public_key_p256"] as? String,
              let data = Data(base64Encoded: pubKeyB64) else { return nil }
        return data
    }
}

// MARK: - Local Models

struct LocalMessage: Identifiable {
    let id: String
    let conversationID: String
    let content: MessageContent
    let isOutgoing: Bool
    var status: MessageStatus
    let timestamp: Date
}

enum MessageContent {
    case text(String)
    case snap(String)
}

enum MessageStatus {
    case sending, sent, delivered, failed
}
