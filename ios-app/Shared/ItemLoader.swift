import ImageIO
import UIKit
import UniformTypeIdentifiers

/// Reads what the sharing app offers. Pictures are copied to `folder`, because the file an app hands over
/// disappears right after. An item that can't be read is left out.
func loadShareInput(from items: [NSExtensionItem], copyingImagesTo folder: URL) async -> ShareInput {
    var input = ShareInput()
    for provider in items.flatMap({ $0.attachments ?? [] }) {
        if provider.hasItemConformingToTypeIdentifier(UTType.propertyList.identifier) {
            input.page = await loadPage(provider) ?? input.page
        } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            if input.images.count < maxImages, let image = await copyImage(provider, to: folder) {
                input.images.append(image)
            }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            if input.url == nil { input.url = await loadObject(provider, NSURL.self) as URL? }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            if input.text == nil { input.text = await loadObject(provider, NSString.self) as String? }
        }
    }
    return input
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
    guard let data = await loadImage(provider)?.pngData() else { return nil }
    return (try? data.write(to: target)) == nil ? nil : target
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
