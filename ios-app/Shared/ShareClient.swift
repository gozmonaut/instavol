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

/// One of several photos saved together as one item (addGroupPhoto in lib/createItem.ts). The ids are made up
/// here, so a photo whose answer got lost can be sent again without being saved twice.
struct PhotoPart: Equatable {
    let itemId: UUID
    let photoId: UUID
}

protocol Saving {
    func saveLink(url: URL, title: String?, text: String?) async throws
    func saveNote(_ text: String) async throws
    /// Without a `part` the picture is an item of its own.
    func saveImage(_ jpeg: Data, part: PhotoPart?) async throws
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

    func saveImage(_ jpeg: Data, part: PhotoPart?) async throws {
        let boundary = "instavol-\(UUID().uuidString)"
        var body = Data()
        if let part {
            for (name, id) in [("itemId", part.itemId), ("photoId", part.photoId)] {
                body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
                body.append(Data("\(id.uuidString.lowercased())\r\n".utf8))
            }
        }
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
