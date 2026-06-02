import Foundation

actor NetworkClient {
    static let shared = NetworkClient()

    private let session: URLSession
    private let jwtManager = JWTManager.shared

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        // HTTP/3 (QUIC) — halves round-trip latency on mobile networks
        config.multipathServiceType = .handover
        config.assumesHTTP3Capable = true
        session = URLSession(configuration: config)
    }

    func perform<T: Decodable>(_ request: URLRequest) async throws -> T {
        let req = try await withBearer(request)
        let (data, response) = try await session.data(for: req)
        try validateResponse(response, data: data)
        return try JSONDecoder.snapinator.decode(T.self, from: data)
    }

    func performVoid(_ request: URLRequest) async throws {
        let req = try await withBearer(request)
        let (_, response) = try await session.data(for: req)
        try validateResponse(response, data: nil)
    }

    func upload(data: Data, to request: URLRequest) async throws {
        let req = try await withBearer(request)
        let (_, response) = try await session.upload(for: req, from: data)
        try validateResponse(response, data: nil)
    }

    // MARK: - Private

    private func withBearer(_ request: URLRequest) async throws -> URLRequest {
        var req = request
        if let token = try? await jwtManager.retrieveAccessToken() {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return req
    }

    private func validateResponse(_ response: URLResponse, data: Data?) throws {
        guard let http = response as? HTTPURLResponse else { return }
        switch http.statusCode {
        case 200...299: return
        case 401: throw NetworkError.unauthorized
        case 403: throw NetworkError.forbidden
        case 404: throw NetworkError.notFound
        case 429: throw NetworkError.rateLimited
        default:
            let message = data.flatMap { String(data: $0, encoding: .utf8) } ?? "Unknown error"
            throw NetworkError.serverError(http.statusCode, message)
        }
    }
}

enum NetworkError: Error {
    case unauthorized
    case forbidden
    case notFound
    case rateLimited
    case serverError(Int, String)
    case decodingFailed
}

extension JSONDecoder {
    static let snapinator: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}

extension JSONEncoder {
    static let snapinator: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()
}
