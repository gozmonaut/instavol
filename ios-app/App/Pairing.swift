import AuthenticationServices
import CryptoKit
import Foundation

enum PairingResult: Equatable {
    case code(String), cancelled, failed
}

let pairingScheme = "instavol"

/// The secret of one pairing attempt (PKCE, RFC 7636). The pairing page only gets its hash, the challenge; the
/// verifier goes straight to the server. So whoever intercepts the instavol:// link has a code but can't use it.
struct PairingSecret {
    let verifier: String

    init() {
        // Swift's default random generator is cryptographically secure.
        verifier = Data((0..<32).map { _ in UInt8.random(in: .min ... .max) }).base64URL
    }

    init(verifier: String) {
        self.verifier = verifier
    }

    var challenge: String { Data(SHA256.hash(data: Data(verifier.utf8))).base64URL }
}

private extension Data {
    var base64URL: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// The page of Instavol that makes a one-time code for this device; see app/iphone-koppelen.
func pairingURL(baseURL: URL, isPad: Bool, challenge: String) -> URL {
    baseURL.appendingPathComponent("iphone-koppelen").appending(queryItems: [
        URLQueryItem(name: "apparaat", value: isPad ? "ipad" : "iphone"),
        URLQueryItem(name: "challenge", value: challenge),
    ])
}

/// Reads the code from the link that the pairing page opens.
func pairingResult(callback: URL?, error: Error?) -> PairingResult {
    if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { return .cancelled }
    guard error == nil, let callback, callback.host == "gekoppeld",
          let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems,
          let code = items.first(where: { $0.name == "code" })?.value, !code.isEmpty else { return .failed }
    return .code(code)
}
