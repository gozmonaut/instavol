import XCTest
@testable import Instavol

@MainActor
final class SessionCookiesTests: XCTestCase {
    private let base = URL(string: "https://instavol.example")!

    private func response(setCookie: String) -> HTTPURLResponse {
        HTTPURLResponse(url: base, statusCode: 200, httpVersion: nil, headerFields: ["Set-Cookie": setCookie])!
    }

    func testHeaderHasOnlyTheCookiesOfInstavol() async {
        let jar = FakeJar()
        let cookies = SessionCookies(web: jar, baseURL: base)
        var header = await cookies.header()
        XCTAssertNil(header)

        jar.add("a", "1", domain: "instavol.example")
        jar.add("b", "2", domain: "ander.example")
        jar.add("c", "3", domain: "notinstavol.example")
        header = await cookies.header()
        XCTAssertEqual(header, "a=1")
    }

    func testRenewedAndExpiredCookiesReachTheWebView() async {
        let jar = FakeJar()
        let cookies = SessionCookies(web: jar, baseURL: base)
        await cookies.store(response(setCookie: "sessie=nieuw; Path=/; Secure; HttpOnly"))
        XCTAssertEqual(jar.cookies.map(\.value), ["nieuw"])

        await cookies.store(response(setCookie: "sessie=; Path=/; Max-Age=0; Secure"))
        XCTAssertTrue(jar.cookies.isEmpty)
    }

    func testClearLeavesOtherSitesAlone() async {
        let jar = FakeJar()
        jar.add("a", "1", domain: "instavol.example")
        jar.add("b", "2", domain: "ander.example")
        await SessionCookies(web: jar, baseURL: base).clear()
        XCTAssertEqual(jar.cookies.map(\.name), ["b"])
    }
}
