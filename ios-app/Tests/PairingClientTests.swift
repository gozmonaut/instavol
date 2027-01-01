import XCTest
@testable import Instavol

final class PairingClientTests: XCTestCase {
    private var client: PairingClient!

    override func setUp() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        client = PairingClient(baseURL: URL(string: "https://instavol.example")!,
                               session: URLSession(configuration: configuration))
    }

    private func assertFails(_ expected: PairingError, line: UInt = #line) async {
        do {
            _ = try await client.redeem(code: "c", verifier: "v")
            XCTFail("expected an error", line: line)
        } catch {
            XCTAssertEqual(error as? PairingError, expected, line: line)
        }
    }

    func testTradesCodeAndVerifierForTheToken() async throws {
        StubProtocol.answer = .success((200, #"{"token":"geheim"}"#))
        let token = try await client.redeem(code: "c", verifier: "v")
        XCTAssertEqual(token, "geheim")

        let request = try XCTUnwrap(StubProtocol.request)
        XCTAssertEqual(request.url?.absoluteString, "https://instavol.example/api/device-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.timeoutInterval, 20)
        let sent = try JSONSerialization.jsonObject(with: StubProtocol.body) as? [String: String]
        XCTAssertEqual(sent, ["code": "c", "verifier": "v"])
    }

    func testRefusedOrUnusableAnswers() async {
        let answers = [(400, #"{"error":"Invalid code"}"#), (500, ""), (200, "{}"), (200, #"{"token":""}"#), (200, "x")]
        for answer in answers {
            StubProtocol.answer = .success(answer)
            await assertFails(.failed)
        }
    }

    func testNoConnection() async {
        StubProtocol.answer = .failure(URLError(.notConnectedToInternet))
        await assertFails(.noConnection)
    }

    func testMessages() {
        XCTAssertEqual(PairingError.noConnection.message, "Geen verbinding met Instavol.")
        XCTAssertEqual(PairingError.failed.message, "Koppelen is niet gelukt, probeer het opnieuw")
    }
}
