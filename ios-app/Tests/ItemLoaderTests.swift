import UIKit
import UniformTypeIdentifiers
import XCTest
@testable import Instavol

final class ItemLoaderTests: XCTestCase {
    private var folder: URL!

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    private func load(_ providers: NSItemProvider...) async -> ShareInput {
        let item = NSExtensionItem()
        item.attachments = providers
        return await loadShareInput(from: [item], copyingImagesTo: folder)
    }

    private func jpeg(_ color: UIColor) -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10)).jpegData(withCompressionQuality: 1) {
            color.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 10, height: 10))
        }
    }

    private func photo(_ data: Data) -> NSItemProvider {
        let provider = NSItemProvider()
        provider.registerFileRepresentation(forTypeIdentifier: UTType.jpeg.identifier, visibility: .all) { done in
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
            try? data.write(to: file)
            done(file, false, nil)
            return nil
        }
        return provider
    }

    func testURL() async {
        let input = await load(NSItemProvider(object: NSURL(string: "https://a.nl")!))
        XCTAssertEqual(input, ShareInput(url: URL(string: "https://a.nl")))
    }

    func testText() async {
        let input = await load(NSItemProvider(object: "hoi" as NSString))
        XCTAssertEqual(input, ShareInput(text: "hoi"))
    }

    func testPhotosAreCopiedInOrder() async throws {
        let (red, blue) = (jpeg(.red), jpeg(.blue))
        let input = await load(photo(red), photo(blue))
        XCTAssertEqual(try input.images.map { try Data(contentsOf: $0) }, [red, blue])
    }

    func testPictureThatIsNotAFile() async throws {
        let image = UIImage(data: jpeg(.red))!
        let input = await load(NSItemProvider(item: image, typeIdentifier: UTType.image.identifier))
        XCTAssertEqual(input.images.count, 1)
        XCTAssertNoThrow(try ImageShrinker.jpeg(from: XCTUnwrap(input.images.first)))
    }

    func testSafariPage() async {
        let results = ["url": "https://a.nl", "title": "A", "selection": "hoi"]
        let plist = [NSExtensionJavaScriptPreprocessingResultsKey: results] as NSDictionary
        let input = await load(NSItemProvider(item: plist, typeIdentifier: UTType.propertyList.identifier))
        XCTAssertEqual(input, ShareInput(page: PageInput(url: "https://a.nl", title: "A", selection: "hoi")))
    }

    func testABrokenItemLeavesTheOthersAlone() async {
        let broken = NSItemProvider()
        broken.registerDataRepresentation(forTypeIdentifier: UTType.jpeg.identifier, visibility: .all) { done in
            done(nil, URLError(.cannotOpenFile))
            return nil
        }
        let input = await load(broken, NSItemProvider(object: "hoi" as NSString))
        XCTAssertEqual(input.text, "hoi")
        XCTAssertEqual(input.images, [])
    }
}
