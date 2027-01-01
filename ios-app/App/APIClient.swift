import Foundation

enum APIError: Error, Equatable {
    case noConnection, unauthorized, failed

    var message: String {
        switch self {
        case .noConnection: "Geen verbinding met Instavol."
        case .unauthorized: "Log opnieuw in."
        case .failed: "Laden is niet gelukt."
        }
    }
}

struct ListQuery: Equatable {
    var q = ""
    var category: String?
    var tag: String?
}

/// What to change about an item; empty fields are left as they are.
struct ItemChange: Encodable, Equatable {
    var title: String?
    var text: String?
    var category: String?
    var tags: [String]?
}

protocol ItemStore {
    func items(_ query: ListQuery) async throws -> [Item]
    func categories() async throws -> [String]
    func tags() async throws -> [String]
    func update(_ id: String, _ change: ItemChange) async throws -> Item
    func delete(_ id: String) async throws
    func reprocess(_ id: String) async throws -> Item
    func setImage(_ id: String, jpeg: Data) async throws -> Item
    func removeImage(_ id: String) async throws -> Item
}

/// Talks to Instavol with the session of the web view; see app/api.
struct APIClient: ItemStore {
    let baseURL: URL
    var session: URLSession = .shared
    var cookies: SessionCookies?

    func items(_ query: ListQuery) async throws -> [Item] {
        struct Answer: Decodable { let links: [Item] }
        let fields = [("q", query.q), ("category", query.category ?? ""), ("tag", query.tag ?? "")]
        var components = URLComponents(url: baseURL.appendingPathComponent("api/links"), resolvingAgainstBaseURL: false)!
        let items = fields.filter { !$0.1.isEmpty }.map { URLQueryItem(name: $0.0, value: $0.1) }
        if !items.isEmpty {
            components.queryItems = items
            // A "+" is left as it is by URLComponents, and the server reads it as a space.
            components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        return try decode(Answer.self, from: await data(for: components.url!)).links
    }

    func categories() async throws -> [String] {
        struct Answer: Decodable { let categories: [String] }
        return try decode(Answer.self, from: await data(for: baseURL.appendingPathComponent("api/categories"))).categories
    }

    func tags() async throws -> [String] {
        struct Answer: Decodable { let tags: [String] }
        return try decode(Answer.self, from: await data(for: baseURL.appendingPathComponent("api/tags"))).tags
    }

    func update(_ id: String, _ change: ItemChange) async throws -> Item {
        try decode(Item.self, from: await send(link(id), method: "PATCH", body: JSONEncoder().encode(change),
                                              contentType: "application/json"))
    }

    func delete(_ id: String) async throws {
        _ = try await send(link(id), method: "DELETE")
    }

    /// The server reads the page and asks for a summary while we wait.
    func reprocess(_ id: String) async throws -> Item {
        try decode(Item.self, from: await send(link(id).appendingPathComponent("reprocess"), method: "POST", timeout: 60))
    }

    func setImage(_ id: String, jpeg: Data) async throws -> Item {
        let boundary = "instavol-\(UUID().uuidString)"
        var body = Data()
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"afbeelding.jpg\"\r\n".utf8))
        body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
        body.append(jpeg)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        return try decode(Item.self, from: await send(link(id).appendingPathComponent("image"), method: "POST", body: body,
                                                      contentType: "multipart/form-data; boundary=\(boundary)", timeout: 60))
    }

    func removeImage(_ id: String) async throws -> Item {
        try decode(Item.self, from: await send(link(id).appendingPathComponent("image"), method: "DELETE"))
    }

    private func link(_ id: String) -> URL {
        baseURL.appendingPathComponent("api/links").appendingPathComponent(id)
    }

    /// Also used for pictures.
    func data(for url: URL) async throws -> Data {
        try await send(url)
    }

    /// The session only goes along to Instavol itself.
    private func send(_ url: URL, method: String = "GET", body: Data? = nil, contentType: String? = nil,
                      timeout: TimeInterval = 20) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = method
        request.httpBody = body
        request.httpShouldHandleCookies = false
        if let contentType { request.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        let isOurs = url.host() == baseURL.host() && url.scheme == baseURL.scheme
        if isOurs, let header = await cookies?.header() {
            request.setValue(header, forHTTPHeaderField: "Cookie")
        }
        // A browser says where a change comes from; some sign-in services refuse changes without it.
        if isOurs, method != "GET", let scheme = baseURL.scheme, let host = baseURL.host() {
            let port = baseURL.port.map { ":\($0)" } ?? ""
            request.setValue("\(scheme)://\(host)\(port)", forHTTPHeaderField: "Origin")
        }

        let data: Data, response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            if Task.isCancelled { throw CancellationError() }
            throw APIError.noConnection
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.failed }
        if isOurs { await cookies?.store(http) }
        switch http.statusCode {
        case 200..<300: return data
        case 401: throw APIError.unauthorized
        default: throw APIError.failed
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let value = try decoder.singleValueContainer().decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: value) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: value) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: value))
        }
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw APIError.failed
        }
    }
}
