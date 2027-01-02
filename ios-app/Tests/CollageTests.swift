import XCTest
@testable import Instavol

final class CollageTests: XCTestCase {
    private let base = URL(string: "https://instavol.example")!

    func testShowsAtMostFourTilesAndCountsTheRest() {
        for (count, shown, hidden) in [(2, 2, 0), (3, 3, 0), (4, 4, 0), (5, 4, 1), (7, 4, 3)] {
            let urls = (1...count).map { URL(string: "https://instavol.example/p/\($0)")! }
            let collage = Collage(urls)
            XCTAssertEqual(collage.shown, Array(urls.prefix(shown)))
            XCTAssertEqual(collage.hidden, hidden)
        }
    }

    private func photos(_ fields: String) throws -> [String] {
        let json = #"{"id":"a","kind":"image","url":null,"title":"T","status":"done","summary":null,"category":null,"tags":[],"notes":[],"errorMessage":null,"readingMinutes":null,"createdAt":0"# + fields + "}"
        return try JSONDecoder().decode(Item.self, from: Data(json.utf8)).photoURLs(base: base).map(\.absoluteString)
    }

    func testThePhotosOfAnItem() throws {
        XCTAssertEqual(try photos(#","imageUrl":"/p/1","photoUrls":["/p/1","/p/2"]"#),
                       ["https://instavol.example/p/1", "https://instavol.example/p/2"])
        XCTAssertEqual(try photos(#","imageUrl":"/p/1","photoUrls":[]"#), ["https://instavol.example/p/1"])
        XCTAssertEqual(try photos(#","imageUrl":"/p/1""#), ["https://instavol.example/p/1"])
        XCTAssertEqual(try photos(""), [])
    }

    func testEverySharedFileHasItsOwnName() {
        XCTAssertEqual(shareFileNames(for: "Uitje", count: 3), ["Uitje.jpg", "Uitje 2.jpg", "Uitje 3.jpg"])
        XCTAssertEqual(shareFileNames(for: "a/b: c", count: 1), ["ab c.jpg"])
        XCTAssertEqual(shareFileNames(for: "", count: 1), ["afbeelding.jpg"])
    }
}
