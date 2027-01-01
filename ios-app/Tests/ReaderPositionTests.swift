import WebKit
import XCTest
@testable import Instavol

@MainActor
final class ReaderPositionTests: XCTestCase {
    /// Like the web reader: its own scrolling element, with an article that arrives later.
    private let page = """
        <div data-leading="normal" style="position:fixed;inset:0;overflow-y:auto"><div id="article"></div></div>
        <script>setTimeout(() => { document.getElementById('article').style.height = '5000px' }, 300)</script>
        """

    private func load() async throws -> WKWebView {
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 300, height: 500))
        webView.loadHTMLString(page, baseURL: nil)
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        return webView
    }

    func testThePositionComesBackAfterTheArticleArrives() async throws {
        let webView = try await load()
        await ReaderPosition.restore(1200, in: webView)
        let position = await ReaderPosition.read(from: webView)
        XCTAssertEqual(position, 1200)
    }
}
