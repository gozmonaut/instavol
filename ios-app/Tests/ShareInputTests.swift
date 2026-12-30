import XCTest
@testable import Instavol

final class ShareInputTests: XCTestCase {
    private let a = URL(string: "https://a.nl")!

    private func page(_ url: String = "https://a.nl", selection: String? = nil) -> PageInput {
        PageInput(url: url, title: "A", selection: selection)
    }

    private func photos(_ count: Int) -> [URL] {
        (0..<count).map { URL(fileURLWithPath: "/tmp/\($0).jpg") }
    }

    func testSafariPageWithSelection() {
        XCTAssertEqual(choosePayload(ShareInput(page: page(selection: " hoi "))), .link(url: a, title: "A", text: "hoi"))
    }

    func testBlankSelectionIsNoNote() {
        XCTAssertEqual(choosePayload(ShareInput(page: page(selection: "  \n"))), .link(url: a, title: "A", text: nil))
    }

    func testURLWithoutPageData() {
        let pdf = URL(string: "https://a.nl/x.pdf")!
        XCTAssertEqual(choosePayload(ShareInput(url: pdf)), .link(url: pdf, title: nil, text: nil))
    }

    func testUnusablePageFallsBackToURL() {
        XCTAssertEqual(choosePayload(ShareInput(page: page("about:blank"), url: a)), .link(url: a, title: nil, text: nil))
    }

    func testLinkWinsFromPhoto() {
        XCTAssertEqual(choosePayload(ShareInput(url: a, images: photos(1))), .link(url: a, title: nil, text: nil))
    }

    func testPhotoWinsFromText() {
        XCTAssertEqual(choosePayload(ShareInput(images: photos(1), text: "hoi")), .images(photos(1)))
    }

    func testAtMostTenPhotos() {
        XCTAssertEqual(choosePayload(ShareInput(images: photos(12))), .images(photos(10)))
    }

    func testTextThatIsOnlyAnAddressIsALink() {
        XCTAssertEqual(choosePayload(ShareInput(text: " https://a.nl ")), .link(url: a, title: nil, text: nil))
    }

    func testTextWithAnAddressInItStaysANote() {
        XCTAssertEqual(choosePayload(ShareInput(text: "kijk op https://a.nl vandaag")), .note("kijk op https://a.nl vandaag"))
        XCTAssertEqual(choosePayload(ShareInput(text: "https://a.nl vandaag")), .note("https://a.nl vandaag"))
    }

    func testNothingToSave() {
        XCTAssertNil(choosePayload(ShareInput()))
        XCTAssertNil(choosePayload(ShareInput(text: " \n ")))
        XCTAssertNil(choosePayload(ShareInput(url: URL(string: "file:///x")!)))
    }

    func testLongTextIsShortened() {
        XCTAssertEqual(choosePayload(ShareInput(text: String(repeating: "a", count: 2500))), .note(String(repeating: "a", count: 2000)))
    }

    func testShorteningCountsLikeTheServerAndKeepsCharactersWhole() {
        let start = String(repeating: "a", count: 1999)
        XCTAssertEqual(shortened(start + "👍"), start)
        XCTAssertEqual(shortened(String(repeating: "👍", count: 1000)).utf16.count, 2000)
    }

    func testPhotosThatDidNotLoad() {
        XCTAssertEqual(choosePayload(ShareInput(missingImages: 1)), .images([], missing: 1))
        XCTAssertEqual(choosePayload(ShareInput(images: photos(2), missingImages: 1)), .images(photos(2), missing: 1))
        XCTAssertEqual(choosePayload(ShareInput(text: "hoi", missingImages: 1)), .note("hoi"))
    }

    func testBaseURL() {
        XCTAssertNotNil(AppConfig.baseURL.host)
    }
}
