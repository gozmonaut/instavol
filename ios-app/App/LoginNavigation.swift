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

/// The app presses the button on the pairing page itself, so there is nothing for the user to see there.
func coversPairingPage(_ url: URL, autoPairs: Bool) -> Bool {
    autoPairs && url.path() == "/iphone-koppelen"
}

/// Presses "Koppel dit apparaat" in the app's own login window, so that signing in is enough. The button is there
/// so that no other app can pair unnoticed; this only answers the request this app made itself.
func autoPairScript(challenge: String) -> String {
    """
    (() => {
      let tries = 0
      const timer = setInterval(() => {
        if (++tries > 600) clearInterval(timer)
        if (location.pathname !== '/iphone-koppelen') return
        if (new URLSearchParams(location.search).get('challenge') !== '\(challenge)') return
        const button = [...document.querySelectorAll('button')].find(b => b.textContent.includes('Koppel dit apparaat'))
        // Before React has taken over the page, a press does nothing.
        if (!button || !Object.keys(button).some(key => key.startsWith('__reactProps'))) return
        clearInterval(timer)
        button.click()
      }, 200)
    })()
    """
}
