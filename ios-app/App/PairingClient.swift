import Foundation

enum PairingError: Error, Equatable {
    case noConnection, failed

    var message: String {
        switch self {
        case .noConnection: "Geen verbinding met Instavol."
        case .failed: "Koppelen is niet gelukt, probeer het opnieuw"
        }
    }
}

/// Trades the one-time code of the pairing page for this device's token; see app/api/device-token.
struct PairingClient {
    let baseURL: URL
    var session: URLSession = .shared

    func redeem(code: String, verifier: String) async throws -> String {
        var request = URLRequest(url: baseURL.appendingPathComponent("api/device-token"), timeoutInterval: 20)
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(["code": code, "verifier": verifier])
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let data: Data, response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw PairingError.noConnection
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let token = try? JSONDecoder().decode([String: String].self, from: data)["token"],
              !token.isEmpty else { throw PairingError.failed }
        return token
    }
}
