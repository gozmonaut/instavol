import AuthenticationServices
import XCTest
@testable import Instavol

final class PairingTests: XCTestCase {
    private func result(_ callback: String) -> PairingResult {
        pairingResult(callback: URL(string: callback), error: nil)
    }

    /// The example of RFC 7636, appendix B; the server's tests use the same one.
    func testChallengeIsTheHashOfTheVerifier() {
        XCTAssertEqual(PairingSecret(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk").challenge,
                       "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    func testEveryAttemptHasItsOwnSecret() {
        let first = PairingSecret().verifier
        XCTAssertNotEqual(first, PairingSecret().verifier)
        XCTAssertNotNil(first.wholeMatch(of: /[A-Za-z0-9_-]{43}/))
    }

    func testAddressOfThePairingPage() {
        let base = URL(string: "https://instavol.example")!
        XCTAssertEqual(pairingURL(baseURL: base, isPad: true, challenge: "x").absoluteString,
                       "https://instavol.example/iphone-koppelen?apparaat=ipad&challenge=x")
        XCTAssertEqual(pairingURL(baseURL: base, isPad: false, challenge: "x").absoluteString,
                       "https://instavol.example/iphone-koppelen?apparaat=iphone&challenge=x")
    }

    func testCodeFromThePairingPage() {
        XCTAssertEqual(result("instavol://gekoppeld?code=a%2Bb"), .code("a+b"))
    }

    func testAnythingElseFails() {
        XCTAssertEqual(result("instavol://gekoppeld?code="), .failed)
        XCTAssertEqual(result("instavol://gekoppeld?token=a"), .failed)
        XCTAssertEqual(result("instavol://gekoppeld"), .failed)
        XCTAssertEqual(result("instavol://anders?code=a"), .failed)
        XCTAssertEqual(pairingResult(callback: nil, error: URLError(.badURL)), .failed)
    }

    func testClosingTheSignInWindowIsNotAnError() {
        let error = ASWebAuthenticationSessionError(.canceledLogin)
        XCTAssertEqual(pairingResult(callback: nil, error: error), .cancelled)
    }
}
