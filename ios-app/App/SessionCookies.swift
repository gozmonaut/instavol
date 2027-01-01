import WebKit

@MainActor
protocol CookieJar {
    func all() async -> [HTTPCookie]
    func set(_ cookie: HTTPCookie) async
    func remove(_ cookie: HTTPCookie) async
}

extension WKHTTPCookieStore: CookieJar {
    func all() async -> [HTTPCookie] { await allCookies() }
    func set(_ cookie: HTTPCookie) async { await setCookie(cookie) }
    func remove(_ cookie: HTTPCookie) async { await deleteCookie(cookie) }
}

/// The session of the web view, which is the only place it is kept. The app's own requests borrow it and hand
/// renewed cookies back.
@MainActor
struct SessionCookies {
    let web: CookieJar
    let baseURL: URL

    private func ours() async -> [HTTPCookie] {
        guard let host = baseURL.host() else { return [] }
        return await web.all().filter { cookie in
            cookie.domain == host || (cookie.domain.hasPrefix(".") && ".\(host)".hasSuffix(cookie.domain))
        }
    }

    /// The Cookie header for a request to Instavol.
    func header() async -> String? {
        let now = Date()
        let pairs = await ours()
            .filter { ($0.expiresDate ?? .distantFuture) > now }
            .map { "\($0.name)=\($0.value)" }
        return pairs.isEmpty ? nil : pairs.joined(separator: "; ")
    }

    func store(_ response: HTTPURLResponse) async {
        guard let url = response.url, let fields = response.allHeaderFields as? [String: String] else { return }
        for cookie in HTTPCookie.cookies(withResponseHeaderFields: fields, for: url) {
            if let expires = cookie.expiresDate, expires <= Date() {
                await web.remove(cookie)
            } else {
                await web.set(cookie)
            }
        }
    }

    func clear() async {
        for cookie in await ours() {
            await web.remove(cookie)
        }
    }
}
