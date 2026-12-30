import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Turns a picture into an upright JPEG that fits Instavol's limits. ImageIO reads it straight at the smaller
/// size, so a large photo is never fully in memory (iOS gives extensions little of it).
enum ImageShrinker {
    static let maxBytes = 4 * 1024 * 1024 // keep in sync with lib/createItem.ts
    static let maxWidth = 2000.0

    static func jpeg(from file: URL) throws -> Data {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let storedWidth = properties[kCGImagePropertyPixelWidth] as? Double,
              let storedHeight = properties[kCGImagePropertyPixelHeight] as? Double,
              storedWidth > 0, storedHeight > 0 else { throw ShareError.failed }

        // Orientations 5 to 8 are stored on their side.
        let onItsSide = (properties[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
        let (fullWidth, fullHeight) = onItsSide ? (storedHeight, storedWidth) : (storedWidth, storedHeight)

        var width = min(fullWidth, maxWidth)
        var quality = 0.85
        for _ in 0..<5 {
            let longestSide = max(width, width * fullHeight / fullWidth).rounded()
            let data = try autoreleasepool { try encode(source, longestSide: longestSide, quality: quality) }
            if data.count <= maxBytes { return data }
            width = (width * 0.75).rounded()
            quality = max(0.6, quality - 0.1)
        }
        throw ShareError.rejected
    }

    private static func encode(_ source: CGImageSource, longestSide: Double, quality: Double) throws -> Data {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide,
        ]
        let data = NSMutableData()
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw ShareError.failed
        }
        CGImageDestinationAddImage(destination, image, [
            kCGImageDestinationLossyCompressionQuality: quality,
            kCGImageDestinationBackgroundColor: CGColor(red: 1, green: 1, blue: 1, alpha: 1), // JPEG has no transparency
        ] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw ShareError.failed }
        return data as Data
    }
}
