import XCTest
@testable import Instavol

final class ItemDestinationTests: XCTestCase {
    private let base = URL(string: "https://instavol.example")!

    private func reader(_ id: String) -> ItemDestination {
        .reader(URL(string: "https://instavol.example/lees/\(id)")!)
    }

    func testNotesPicturesAndSavedArticlesOpenInTheReader() {
        XCTAssertEqual(destination(for: sample("n", kind: "note", url: nil), baseURL: base), reader("n"))
        XCTAssertEqual(destination(for: sample("i", kind: "image", url: nil), baseURL: base), reader("i"))
        XCTAssertEqual(destination(for: sample("a", readingMinutes: 3), baseURL: base), reader("a"))
    }

    func testALinkWithoutSavedArticleOpensTheSite() {
        XCTAssertEqual(destination(for: sample("l"), baseURL: base), .site(URL(string: "https://a.example")!))
        XCTAssertEqual(destination(for: sample("x", url: "ftp://a.example"), baseURL: base), reader("x"))
    }
}
