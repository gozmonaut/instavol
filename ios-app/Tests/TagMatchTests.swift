import XCTest
@testable import Instavol

final class TagMatchTests: XCTestCase {
    func testWithoutTextAllTagsStayInOrder() {
        XCTAssertEqual(matchTags(["b", "a"], typed: "  "), ["b", "a"])
    }

    func testBestMatchFirst() {
        let tags = ["answer", "ios swift", "swiftui", "sw"]
        XCTAssertEqual(matchTags(tags, typed: "SW"), ["sw", "swiftui", "ios swift", "answer"])
        XCTAssertEqual(matchTags(tags, typed: "x"), [])
    }
}
