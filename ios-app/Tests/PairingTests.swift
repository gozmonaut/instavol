import AuthenticationServices
import XCTest
@testable import Instavol

final class PairingTests: XCTestCase {
    private func result(_ callback: String, code: String = "x") -> PairingResult {
        pairingResult(callback: URL(string: callback), error: nil, expectedCode: code)
    }

    func testAddressOfThePairingPage() {
        let base = URL(string: "https://instavol.example")!
        XCTAssertEqual(pairingURL(baseURL: base, isPad: true, code: "x").absoluteString,
                       "https://instavol.example/iphone-koppelen?apparaat=ipad&code=x")
        XCTAssertEqual(pairingURL(baseURL: base, isPad: false, code: "x").absoluteString,
                       "https://instavol.example/iphone-koppelen?apparaat=iphone&code=x")
    }

    func testTokenWithTheRightCode() {
        XCTAssertEqual(result("instavol://gekoppeld?token=a%2Bb&code=x"), .paired(token: "a+b"))
    }

    func testAnythingElseFails() {
        XCTAssertEqual(result("instavol://gekoppeld?token=a&code=y"), .failed)
        XCTAssertEqual(result("instavol://gekoppeld?token=a"), .failed)
        XCTAssertEqual(result("instavol://gekoppeld?token=&code=x"), .failed)
        XCTAssertEqual(result("instavol://gekoppeld?code=x"), .failed)
        XCTAssertEqual(result("instavol://anders?token=a&code=x"), .failed)
        XCTAssertEqual(pairingResult(callback: nil, error: URLError(.badURL), expectedCode: "x"), .failed)
    }

    func testClosingTheSignInWindowIsNotAnError() {
        let error = ASWebAuthenticationSessionError(.canceledLogin)
        XCTAssertEqual(pairingResult(callback: nil, error: error, expectedCode: "x"), .cancelled)
    }
}
