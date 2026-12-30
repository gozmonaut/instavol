import ImageIO
import UIKit
import UniformTypeIdentifiers

/// Reads what the sharing app offers. Pictures are copied to `folder`, because the file an app hands over
/// disappears right after. One item can hold several kinds of content; the next is tried when one can't be read.
func loadShareInput(from items: [NSExtensionItem], copyingImagesTo folder: URL) async -> ShareInput {
    var input = ShareInput()
    for provider in items.flatMap({ $0.attachments ?? [] }) {
        if provider.offers(.propertyList), let page = await loadPage(provider) {
            input.page = page
            continue
        }
        if provider.offers(.image), let image = await copyImage(provider, to: folder) {
            input.images.append(image)
            continue
        }
        if provider.offers(.url), let url = await loadObject(provider, NSURL.self) as URL?, webURL(url.absoluteString) != nil {
            input.url = input.url ?? url
            continue
        }
        if provider.offers(.plainText), let text = await loadObject(provider, NSString.self) as String? {
            input.text = input.text ?? text
            continue
        }
        if provider.offers(.image) || provider.offers(.movie) {
            input.missingImages += 1
        }
    }
    return input
}

private extension NSItemProvider {
    func offers(_ type: UTType) -> Bool { hasItemConformingToTypeIdentifier(type.identifier) }
}

private func loadObject<T: NSItemProviderReading>(_ provider: NSItemProvider, _ type: T.Type) async -> T? {
    await withCheckedContinuation { continuation in
        _ = provider.loadObject(ofClass: type) { object, _ in continuation.resume(returning: object as? T) }
    }
}

private func loadPage(_ provider: NSItemProvider) async -> PageInput? {
    let plist: [String: Any]? = await withCheckedContinuation { continuation in
        provider.loadItem(forTypeIdentifier: UTType.propertyList.identifier) { item, _ in
            continuation.resume(returning: item as? [String: Any])
        }
    }
    guard let plist,
          let results = plist[NSExtensionJavaScriptPreprocessingResultsKey] as? [String: Any],
          let url = results["url"] as? String else { return nil }
    return PageInput(url: url, title: results["title"] as? String, selection: results["selection"] as? String)
}

private func copyImage(_ provider: NSItemProvider, to folder: URL) async -> URL? {
    let target = folder.appendingPathComponent(UUID().uuidString)
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

    let copied: Bool = await withCheckedContinuation { continuation in
        _ = provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { file, _ in
            guard let file else { return continuation.resume(returning: false) }
            continuation.resume(returning: (try? FileManager.default.copyItem(at: file, to: target)) != nil)
        }
    }
    if copied, isPicture(target) { return target }

    // Some apps (a fresh screenshot, for example) share the picture itself: the "file" is then an archived
    // UIImage, or missing.
    try? FileManager.default.removeItem(at: target)
    guard let data = await loadImage(provider).map(uprightJPEG) else { return nil }
    return (try? data.write(to: target)) == nil ? nil : target
}

/// Drawing applies the rotation and brings the picture down to the width that is saved anyway.
private func uprightJPEG(_ image: UIImage) -> Data {
    let pixelWidth = image.size.width * image.scale
    let width = min(pixelWidth, ImageShrinker.maxWidth).rounded()
    let size = CGSize(width: width, height: (width * image.size.height / image.size.width).rounded())
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.95) { context in
        UIColor.white.setFill() // JPEG has no transparency
        context.fill(CGRect(origin: .zero, size: size))
        image.draw(in: CGRect(origin: .zero, size: size))
    }
}

private func isPicture(_ file: URL) -> Bool {
    CGImageSourceCreateWithURL(file as CFURL, nil).map { CGImageSourceGetCount($0) > 0 } ?? false
}

private func loadImage(_ provider: NSItemProvider) async -> UIImage? {
    if let image = await loadObject(provider, UIImage.self) { return image }
    return await withCheckedContinuation { continuation in
        provider.loadItem(forTypeIdentifier: UTType.image.identifier) { item, _ in
            let archived = (item as? Data).flatMap { try? NSKeyedUnarchiver.unarchivedObject(ofClass: UIImage.self, from: $0) }
            continuation.resume(returning: item as? UIImage ?? archived)
        }
    }
}
