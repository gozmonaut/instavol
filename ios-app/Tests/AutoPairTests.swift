import WebKit
import XCTest
@testable import Instavol

@MainActor
final class AutoPairTests: XCTestCase {
    /// Like the pairing page: the button only works once React has taken it over, a moment after loading.
    private let page = """
        <button type="button" onclick="window.presses = (window.presses || 0) + 1">Koppel dit apparaat</button>
        <script>setTimeout(() => { document.querySelector('button').__reactProps$x = {} }, 400)</script>
        """

    private func presses(at address: String) async throws -> Int {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.addUserScript(
            WKUserScript(source: autoPairScript(challenge: "abc123"), injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.loadHTMLString(page, baseURL: URL(string: address))
        try await Task.sleep(for: .seconds(2))
        return try await webView.evaluateJavaScript("window.presses || 0") as? Int ?? -1
    }

    func testPressesTheButtonOnceOnOurOwnPairingPage() async throws {
        let presses = try await presses(at: "https://instavol.example/iphone-koppelen?apparaat=iphone&challenge=abc123")
        XCTAssertEqual(presses, 1)
    }

    func testLeavesOtherPagesAndOtherRequestsAlone() async throws {
        let elsewhere = try await presses(at: "https://instavol.example/login?challenge=abc123")
        XCTAssertEqual(elsewhere, 0)
        let someoneElses = try await presses(at: "https://instavol.example/iphone-koppelen?apparaat=iphone&challenge=zzz")
        XCTAssertEqual(someoneElses, 0)
    }
}
