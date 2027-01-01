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

protocol ItemSource {
    func items(_ query: ListQuery) async throws -> [Item]
    func categories() async throws -> [String]
}

/// Reads from Instavol with the session of the web view; see app/api.
struct APIClient: ItemSource {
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

    /// Also used for pictures. The session only goes along to Instavol itself.
    func data(for url: URL) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.httpShouldHandleCookies = false
        let isOurs = url.host() == baseURL.host() && url.scheme == baseURL.scheme
        if isOurs, let header = await cookies?.header() {
            request.setValue(header, forHTTPHeaderField: "Cookie")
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
