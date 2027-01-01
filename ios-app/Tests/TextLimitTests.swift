import XCTest
@testable import Instavol

final class TextLimitTests: XCTestCase {
    func testTypingInTheMiddleOfAFullTextIsRefused() {
        XCTAssertEqual("abXcde".limited(to: 5, replacing: "abcde"), "abcde")
    }

    func testAPasteIsCutWhereItWasPasted() {
        XCTAssertEqual("abXYZef".limited(to: 5, replacing: "abef"), "abXef")
    }

    func testAnEmojiThatDoesNotFitIsLeftOut() {
        XCTAssertEqual("a👍b".limited(to: 3, replacing: "ab"), "ab")
    }

    /// Titles saved by the share menu can be longer than the server accepts on a rename.
    func testATooLongTextCanBeShortenedBitByBit() {
        XCTAssertEqual("abcdefg".limited(to: 5, replacing: "abcdefgh"), "abcdefg")
        XCTAssertEqual("abcdefghi".limited(to: 5, replacing: "abcdefgh"), "abcdefgh")
    }

    func testATextThatFitsIsLeftAlone() {
        XCTAssertEqual("abcd".limited(to: 5, replacing: "abc"), "abcd")
    }
}
