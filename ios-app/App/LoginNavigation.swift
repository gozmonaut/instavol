import Foundation

enum LoginStep: Equatable {
    case allow, paired(URL), backToPairing
}

/// What to do with a page the login window is about to show. The start page is where registering and an
/// ordinary login end up; the app wants the pairing page.
func loginStep(for url: URL, baseURL: URL) -> LoginStep {
    if url.scheme == pairingScheme { return .paired(url) }
    if url.host() == baseURL.host(), url.path().isEmpty || url.path() == "/" { return .backToPairing }
    return .allow
}

/// Whether a page could not be loaded; stopping a navigation ourselves is not that.
func isLoadFailure(_ error: Error) -> Bool {
    let error = error as NSError
    if error.domain == NSURLErrorDomain, error.code == NSURLErrorCancelled { return false }
    return !(error.domain == "WebKitErrorDomain" && error.code == 102)
}
