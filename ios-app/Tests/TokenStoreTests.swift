import XCTest
@testable import Instavol

final class TokenStoreTests: XCTestCase {
    override func setUp() { TokenStore.delete() }
    override func tearDown() { TokenStore.delete() }

    func testSaveReadReplaceDelete() throws {
        XCTAssertNil(TokenStore.read())
        try TokenStore.save("eerste")
        XCTAssertEqual(TokenStore.read(), "eerste")
        try TokenStore.save("tweede")
        XCTAssertEqual(TokenStore.read(), "tweede")
        TokenStore.delete()
        XCTAssertNil(TokenStore.read())
    }
}
