import WebKit

/// Where in the article the web reader is, so a reload can go back there.
@MainActor
enum ReaderPosition {
    /// The web reader scrolls in its own element (app/components/Reader.tsx), not the page.
    private static let reader = "document.querySelector('[data-leading]')"

    static func read(from webView: WKWebView) async -> Double {
        let value = try? await webView.callAsyncJavaScript("return \(reader)?.scrollTop ?? 0", contentWorld: .page)
        return (value as? NSNumber)?.doubleValue ?? 0
    }

    /// The article is fetched after the page has loaded, so this waits until it is long enough.
    static func restore(_ position: Double, in webView: WKWebView) async {
        let script = """
            for (let tries = 0; tries < 50; tries++) {
                const element = \(reader)
                if (element && element.scrollHeight - element.clientHeight >= position) break
                await new Promise(resolve => setTimeout(resolve, 100))
            }
            const element = \(reader)
            if (element) element.scrollTop = position
            """
        _ = try? await webView.callAsyncJavaScript(script, arguments: ["position": position], contentWorld: .page)
    }
}
