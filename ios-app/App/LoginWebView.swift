import SwiftUI
import WebKit

/// Signing in on Instavol's own pages, ending on the pairing page. The session stays in the web view's store.
struct LoginWebView: UIViewRepresentable {
    let start: URL
    let baseURL: URL
    let onPaired: (URL) -> Void
    let onPage: (URL) -> Void
    let onFailed: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.navigationDelegate = context.coordinator
        context.coordinator.observe(webView)
        webView.load(URLRequest(url: start))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var parent: LoginWebView
        private var observation: NSKeyValueObservation?

        init(_ parent: LoginWebView) {
            self.parent = parent
        }

        /// Signing in moves on without loading a page, so the address itself is watched.
        func observe(_ webView: WKWebView) {
            observation = webView.observe(\.url, options: .new) { [weak self] webView, _ in
                MainActor.assumeIsolated {
                    guard let self, let url = webView.url else { return }
                    if loginStep(for: url, baseURL: self.parent.baseURL) == .backToPairing {
                        webView.load(URLRequest(url: self.parent.start))
                    } else {
                        self.parent.onPage(url)
                    }
                }
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if isLoadFailure(error) { parent.onFailed() }
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { return decisionHandler(.allow) }
            switch loginStep(for: url, baseURL: parent.baseURL) {
            case .allow:
                decisionHandler(.allow)
            case .paired(let callback):
                decisionHandler(.cancel)
                parent.onPaired(callback)
            case .backToPairing:
                decisionHandler(.cancel)
                webView.load(URLRequest(url: parent.start))
            }
        }
    }
}
