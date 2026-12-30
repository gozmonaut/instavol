import ImageIO
import UIKit
import UniformTypeIdentifiers
import XCTest
@testable import Instavol

final class ImageShrinkerTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    /// Red on the left half, blue on the right; `noise` makes it compress badly.
    private func picture(_ width: Int, _ height: Int, orientation: Int = 1, noise: Bool = false) throws -> URL {
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        var random = SystemRandomNumberGenerator()
        for y in 0..<height {
            for x in 0..<width {
                let i = (y * width + x) * 4
                if noise {
                    let r = random.next()
                    pixels[i] = UInt8(truncatingIfNeeded: r)
                    pixels[i + 1] = UInt8(truncatingIfNeeded: r >> 8)
                    pixels[i + 2] = UInt8(truncatingIfNeeded: r >> 16)
                } else {
                    pixels[i] = x < width / 2 ? 255 : 0
                    pixels[i + 1] = 0
                    pixels[i + 2] = x < width / 2 ? 0 : 255
                }
            }
        }
        let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                            provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil,
                            shouldInterpolate: false, intent: .defaultIntent)!
        let file = folder.appendingPathComponent("\(UUID().uuidString).jpg")
        let destination = CGImageDestinationCreateWithURL(file as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyOrientation: orientation] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return file
    }

    private func size(_ data: Data) throws -> CGSize {
        let image = try XCTUnwrap(UIImage(data: data)?.cgImage)
        return CGSize(width: image.width, height: image.height)
    }

    func testWidePictureBecomes2000Wide() throws {
        XCTAssertEqual(try size(ImageShrinker.jpeg(from: picture(4000, 3000))), CGSize(width: 2000, height: 1500))
    }

    func testTallScreenshotKeepsItsWidth() throws {
        XCTAssertEqual(try size(ImageShrinker.jpeg(from: picture(1000, 6000))), CGSize(width: 1000, height: 6000))
    }

    func testSmallPictureIsNotEnlarged() throws {
        XCTAssertEqual(try size(ImageShrinker.jpeg(from: picture(800, 600))), CGSize(width: 800, height: 600))
    }

    func testRotatedPhotoComesOutUpright() throws {
        let data = try ImageShrinker.jpeg(from: picture(400, 200, orientation: 6))
        XCTAssertEqual(try size(data), CGSize(width: 200, height: 400))
        XCTAssertEqual(UIImage(data: data)?.imageOrientation, .up)
    }

    func testNoisyPictureFitsTheLimit() throws {
        let file = try picture(3000, 3000, noise: true)
        let data = try ImageShrinker.jpeg(from: file)
        XCTAssertLessThanOrEqual(data.count, 4 * 1024 * 1024)
        XCTAssertGreaterThan(try size(data).width, 600)
    }

    func testFileThatIsNoPicture() throws {
        let file = folder.appendingPathComponent("x.jpg")
        try Data("geen foto".utf8).write(to: file)
        XCTAssertThrowsError(try ImageShrinker.jpeg(from: file))
    }
}
