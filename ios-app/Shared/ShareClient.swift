import Foundation

enum ShareError: Error, Equatable {
    case noConnection, unauthorized, rejected, failed

    var message: String {
        switch self {
        case .noConnection: "Geen verbinding met Instavol."
        case .unauthorized: "Koppeling verlopen. Log in de app uit en weer in."
        case .rejected: "Dit kan Instavol niet bewaren."
        case .failed: "Bewaren is niet gelukt."
        }
    }
}

protocol Saving {
    func saveLink(url: URL, title: String?, text: String?) async throws
    func saveNote(_ text: String) async throws
    func saveImage(_ jpeg: Data) async throws
}

/// Talks to Instavol's /api/share.
struct ShareClient: Saving {
    let baseURL: URL
    let token: String
    var session: URLSession = .shared

    func saveLink(url: URL, title: String?, text: String?) async throws {
        var body = ["url": url.absoluteString]
        body["title"] = title
        body["text"] = text
        try await post(JSONEncoder().encode(body), contentType: "application/json")
    }

    func saveNote(_ text: String) async throws {
        try await post(JSONEncoder().encode(["text": text]), contentType: "application/json")
    }

    func saveImage(_ jpeg: Data) async throws {
        let boundary = "instavol-\(UUID().uuidString)"
        var body = Data()
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"afbeelding.jpg\"\r\n".utf8))
        body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
        body.append(jpeg)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        try await post(body, contentType: "multipart/form-data; boundary=\(boundary)")
    }

    private func post(_ body: Data, contentType: String) async throws {
        var request = URLRequest(url: baseURL.appendingPathComponent("api/share"), timeoutInterval: 20)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")

        let response: URLResponse
        do {
            (_, response) = try await session.data(for: request)
        } catch {
            throw ShareError.noConnection
        }
        switch (response as? HTTPURLResponse)?.statusCode {
        case .some(200..<300): return
        case 400: throw ShareError.rejected
        case 401: throw ShareError.unauthorized
        default: throw ShareError.failed
        }
    }
}
