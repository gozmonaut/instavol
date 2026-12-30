import AuthenticationServices
import Foundation

enum PairingResult: Equatable {
    case paired(token: String), cancelled, failed
}

let pairingScheme = "instavol"

/// The page of Instavol that makes a token for this device; see app/iphone-koppelen.
func pairingURL(baseURL: URL, isPad: Bool, code: String) -> URL {
    baseURL.appendingPathComponent("iphone-koppelen").appending(queryItems: [
        URLQueryItem(name: "apparaat", value: isPad ? "ipad" : "iphone"),
        URLQueryItem(name: "code", value: code),
    ])
}

/// Accepts a token only together with the code this app sent along.
func pairingResult(callback: URL?, error: Error?, expectedCode: String) -> PairingResult {
    if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { return .cancelled }
    guard error == nil, let callback, callback.host == "gekoppeld",
          let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems,
          items.first(where: { $0.name == "code" })?.value == expectedCode,
          let token = items.first(where: { $0.name == "token" })?.value, !token.isEmpty else { return .failed }
    return .paired(token: token)
}
