import SafariServices
import SwiftUI
import WebKit

struct WebPage: Identifiable {
    let url: URL
    var id: URL { url }
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

/// The web reader of one item (app/lees), with the navigation of the app around it.
struct ReaderScreen: View {
    let url: URL
    let baseURL: URL
    /// Goes up when the item was changed from the menu.
    let revision: Int
    let onChanged: () -> Void
    let onSessionEnded: () -> Void

    @State private var site: WebPage?
    @State private var failed = false

    var body: some View {
        ReaderWebView(url: url, baseURL: baseURL, revision: revision, onChanged: onChanged, onSessionEnded: onSessionEnded,
                      onOpen: open, onFailed: { failed = true })
            .ignoresSafeArea(edges: .bottom)
            .overlay {
                if failed {
                    ContentUnavailableView("Geen verbinding met Instavol.", systemImage: "wifi.slash")
                        .background(Color(.systemBackground))
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(item: $site) { SafariView(url: $0.url).ignoresSafeArea() }
    }

    private func open(_ link: URL) {
        // The in-app Safari only takes web addresses; mail and phone links go to their own app.
        if link.scheme == "https" || link.scheme == "http" {
            site = WebPage(url: link)
        } else {
            UIApplication.shared.open(link)
        }
    }
}

private struct ReaderWebView: UIViewRepresentable {
    let url: URL
    let baseURL: URL
    let revision: Int
    let onChanged: () -> Void
    let onSessionEnded: () -> Void
    let onOpen: (URL) -> Void
    let onFailed: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(context.coordinator, name: "instavol")
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if context.coordinator.parent.revision != revision { context.coordinator.reload(webView) }
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var parent: ReaderWebView
        /// The place to go back to once the reload is done.
        private var position: Double?

        init(_ parent: ReaderWebView) {
            self.parent = parent
        }

        func reload(_ webView: WKWebView) {
            Task {
                // A reload that is still under way shows the top; keep the place from before it.
                if position == nil { position = await ReaderPosition.read(from: webView) }
                webView.reload()
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard let target = position else { return }
            Task {
                await ReaderPosition.restore(target, in: webView)
                position = nil
            }
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            if (message.body as? [String: Any])?["type"] as? String == "unauthorized" {
                parent.onSessionEnded()
            } else {
                parent.onChanged()
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { return decisionHandler(.allow) }
            if url.host() == parent.baseURL.host(), url.path() == "/login" || url.path() == "/geen-toegang" {
                decisionHandler(.cancel)
                return parent.onSessionEnded()
            }
            // A link in the article leaves the reader; a jump within the page does not.
            if action.navigationType == .linkActivated, url.path() != parent.url.path() || url.host() != parent.url.host() {
                decisionHandler(.cancel)
                return parent.onOpen(url)
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if isLoadFailure(error) { parent.onFailed() }
        }

        /// Links with target="_blank".
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url { parent.onOpen(url) }
            return nil
        }

        /// Without this, window.confirm answers "no" and deleting a note silently does nothing.
        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor (Bool) -> Void) {
            var presenter = webView.window?.rootViewController
            while let next = presenter?.presentedViewController { presenter = next }
            guard let presenter else { return completionHandler(false) }
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Annuleer", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "Verwijder", style: .destructive) { _ in completionHandler(true) })
            presenter.present(alert, animated: true)
        }
    }
}
