import SwiftUI
import WebKit
import XCTest
@testable import Instavol

/// The real reader screen, pushed on a navigation stack, with a page that says what the web reader says
/// when a photo is opened (app/lees).
@MainActor
final class ReaderScreenTests: XCTestCase {
    private var window: UIWindow!
    private var changes = 0

    override func tearDown() {
        window?.isHidden = true
        window = nil
    }

    private func openReader() async throws -> (UINavigationController, WKWebView) {
        let item = Item(id: "1", kind: "image", url: nil, title: "Uitje", status: "done", summary: nil, category: nil,
                        tags: [], notes: [], imageUrl: nil, errorMessage: nil, readingMinutes: nil, createdAt: Date())
        let page = URL(string: "data:text/html,<p>Uitje</p>")!
        let reader = ReaderScreen(url: page, baseURL: URL(string: "https://instavol.example")!, item: item, isBusy: false,
                                  revision: 0, perform: { _ in }, onChanged: { self.changes += 1 }, onSessionEnded: {})
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: NavigationStack(path: .constant([1])) {
            Text("Lijst").navigationDestination(for: Int.self) { _ in reader }
        })
        window.makeKeyAndVisible()
        try await wait("the page to load") { self.webView?.isLoading == false && self.webView?.url != nil }
        return (try XCTUnwrap(navigation(in: window.rootViewController)), try XCTUnwrap(webView))
    }

    private var webView: WKWebView? { find(in: window) }

    private func find(in view: UIView?) -> WKWebView? {
        guard let view else { return nil }
        return view as? WKWebView ?? view.subviews.lazy.compactMap { self.find(in: $0) }.first
    }

    private func navigation(in controller: UIViewController?) -> UINavigationController? {
        guard let controller else { return nil }
        return controller as? UINavigationController ?? controller.children.lazy.compactMap { self.navigation(in: $0) }.first
    }

    private func wait(_ what: String, until done: () -> Bool) async throws {
        for _ in 0..<100 where !done() { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(done(), "waited for \(what)")
    }

    private func say(open: Bool, in page: WKWebView) async throws {
        _ = try await page.evaluateJavaScript(
            "window.webkit.messageHandlers.instavol.postMessage({ type: 'fullscreen', open: \(open) }); 0")
    }

    private func canSwipeBack(_ navigation: UINavigationController) -> [Bool] {
        var gestures = [navigation.interactivePopGestureRecognizer?.isEnabled ?? true]
        if #available(iOS 26, *) { gestures.append(navigation.interactiveContentPopGestureRecognizer?.isEnabled ?? true) }
        return gestures
    }

    func testAnOpenPhotoHidesTheButtonsAndHoldsBackTheSwipe() async throws {
        let (navigation, page) = try await openReader()
        XCTAssertFalse(navigation.isNavigationBarHidden)
        let before = canSwipeBack(navigation)

        try await say(open: true, in: page)
        try await wait("the buttons to go") { navigation.isNavigationBarHidden }
        XCTAssertFalse(canSwipeBack(navigation).contains(true))

        try await say(open: false, in: page)
        try await wait("the buttons to come back") { !navigation.isNavigationBarHidden }
        XCTAssertEqual(canSwipeBack(navigation), before)
        XCTAssertEqual(changes, 0, "an opened photo is not a changed item")
    }

    func testAReloadBringsTheButtonsBack() async throws {
        let (navigation, page) = try await openReader()
        let before = canSwipeBack(navigation)
        try await say(open: true, in: page)
        try await wait("the buttons to go") { navigation.isNavigationBarHidden }
        page.reload()
        try await wait("the buttons to come back") { !navigation.isNavigationBarHidden }
        XCTAssertEqual(canSwipeBack(navigation), before)
    }

    /// iOS can drop the page to save memory while the app is in the background.
    func testAPageThatIsGoneLoadsAgainAndBringsTheButtonsBack() async throws {
        let (navigation, page) = try await openReader()
        _ = try await page.evaluateJavaScript("window.old = true; 0")
        try await say(open: true, in: page)
        try await wait("the buttons to go") { navigation.isNavigationBarHidden }
        page.navigationDelegate?.webViewWebContentProcessDidTerminate?(page)
        try await wait("the buttons to come back") { !navigation.isNavigationBarHidden }
        try await wait("the page to load") { !page.isLoading }
        let isOld = try await page.evaluateJavaScript("window.old === true") as? Bool
        XCTAssertEqual(isOld, false, "the page was not loaded again")
    }
}
