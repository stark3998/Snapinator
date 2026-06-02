import Foundation
import Observation

enum WSConnectionState: Sendable {
    case disconnected
    case connecting
    case connected
    case reconnecting(attempt: Int)
}

// Prefetch channel — fires when a snap.new event arrives so the app can
// download the encrypted blob in the background before the user taps it.
let snapPrefetchChannel = AsyncStream<(conversationID: String, snapID: String)>.makeStream()

actor WebSocketManager {
    static let shared = WebSocketManager()

    @MainActor private(set) var state: WSConnectionState = .disconnected

    private var task: URLSessionWebSocketTask?
    private let session = URLSession(configuration: {
        let c = URLSessionConfiguration.default
        c.multipathServiceType = .handover
        c.assumesHTTP3Capable = true
        return c
    }())
    private let messageStream = AsyncStream<[String: Any]>.makeStream()

    var messages: AsyncStream<[String: Any]> { messageStream.stream }

    func connect(token: String) async {
        await setConnectionState(.connecting)
        var components = URLComponents(url: Configuration.wsBaseURL.appendingPathComponent("/ws"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "token", value: token)]
        task = session.webSocketTask(with: URLRequest(url: components.url!))
        task?.resume()
        await setConnectionState(.connected)
        await startReceiving()
    }

    func disconnect() async {
        task?.cancel(with: .normalClosure, reason: nil)
        task = nil
        await setConnectionState(.disconnected)
    }

    func send(_ payload: [String: Any]) async throws {
        guard let task else { throw WSError.notConnected }
        let data = try JSONSerialization.data(withJSONObject: payload)
        try await task.send(.data(data))
    }

    // MARK: - Private

    private func startReceiving() async {
        guard let task else { return }
        while true {
            do {
                let message = try await task.receive()
                switch message {
                case .data(let data):
                    route(data: data)
                case .string(let text):
                    if let data = text.data(using: .utf8) { route(data: data) }
                @unknown default: break
                }
            } catch {
                break
            }
        }
        await handleDisconnect()
    }

    private func route(data: Data) {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }

        // Fire prefetch for snap.new before yielding to subscribers
        if let type = obj["type"] as? String, type == "snap.new",
           let payload = obj["payload"] as? [String: Any],
           let convID = payload["conversation_id"] as? String,
           let snapID = payload["message_id"] as? String {
            snapPrefetchChannel.continuation.yield((conversationID: convID, snapID: snapID))
        }

        messageStream.continuation.yield(obj)
    }

    private func handleDisconnect() async {
        var delay: Duration = .seconds(1)
        var attempt = 0
        while true {
            attempt += 1
            await setConnectionState(.reconnecting(attempt: attempt))
            try? await Task.sleep(for: delay)
            guard let token = try? await JWTManager.shared.retrieveAccessToken() else { return }
            await connect(token: token)
            if case .connected = await state { return }
            delay = min(delay * 2, .seconds(30))
        }
    }

    @MainActor
    private func setConnectionState(_ s: WSConnectionState) {
        state = s
    }
}

enum WSError: Error {
    case notConnected
}

struct AnyCodable: Codable, Sendable {
    let value: Any
    init(_ value: Any) { self.value = value }

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) { value = s }
        else if let i = try? c.decode(Int.self) { value = i }
        else if let d = try? c.decode(Double.self) { value = d }
        else if let b = try? c.decode(Bool.self) { value = b }
        else { value = "" }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch value {
        case let s as String: try c.encode(s)
        case let i as Int: try c.encode(i)
        case let d as Double: try c.encode(d)
        case let b as Bool: try c.encode(b)
        default: try c.encodeNil()
        }
    }
}
