import XCTest
@testable import Instavol

final class LoginNavigationTests: XCTestCase {
    private let base = URL(string: "https://instavol.example")!

    private func step(_ address: String) -> LoginStep {
        loginStep(for: URL(string: address)!, baseURL: base)
    }

    func testTheAppTakesOverThePairingLink() {
        let link = "instavol://gekoppeld?code=x"
        XCTAssertEqual(step(link), .paired(URL(string: link)!))
    }

    func testTheStartPageLeadsBackToPairing() {
        XCTAssertEqual(step("https://instavol.example/"), .backToPairing)
        XCTAssertEqual(step("https://instavol.example"), .backToPairing)
    }

    func testOtherPagesAreShown() {
        for path in ["login", "registreren", "wachtwoord-vergeten", "geen-toegang", "iphone-koppelen?apparaat=iphone"] {
            XCTAssertEqual(step("https://instavol.example/\(path)"), .allow, path)
        }
        XCTAssertEqual(step("https://ander.example/"), .allow)
    }
}

final class PairingCoverTests: XCTestCase {
    private func covers(_ path: String, autoPairs: Bool = true) -> Bool {
        coversPairingPage(URL(string: "https://instavol.example/\(path)")!, autoPairs: autoPairs)
    }

    func testThePairingPageIsCoveredWhileTheAppPressesItsButton() {
        XCTAssertTrue(covers("iphone-koppelen?apparaat=iphone&challenge=abc"))
    }

    func testEverythingTheUserHasToDoStaysInSight() {
        XCTAssertFalse(covers("login"))
        XCTAssertFalse(covers("geen-toegang"))
        // After a failed attempt the button is the user's again.
        XCTAssertFalse(covers("iphone-koppelen?challenge=abc", autoPairs: false))
    }
}

final class LoadFailureTests: XCTestCase {
    func testOnlyRealFailuresCount() {
        XCTAssertTrue(isLoadFailure(URLError(.notConnectedToInternet)))
        XCTAssertTrue(isLoadFailure(URLError(.timedOut)))
        XCTAssertFalse(isLoadFailure(URLError(.cancelled)))
        // WebKit reports a navigation the app itself stopped this way.
        XCTAssertFalse(isLoadFailure(NSError(domain: "WebKitErrorDomain", code: 102)))
    }
}
