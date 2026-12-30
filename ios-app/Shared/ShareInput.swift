import Foundation

/// What Safari tells about the page being shared (see PageReader.js).
struct PageInput: Equatable {
    var url: String
    var title: String?
    var selection: String?
}

/// Everything another app offered in the share sheet, before choosing what to save.
struct ShareInput: Equatable {
    var page: PageInput?
    var url: URL?
    /// Local copies of the shared pictures.
    var images: [URL] = []
    var text: String?
    /// Pictures that could not be loaded, and videos, which Instavol can't save.
    var missingImages = 0
}

enum SharePayload: Equatable {
    case link(url: URL, title: String?, text: String?)
    case images([URL], missing: Int = 0)
    case note(String)
}

let maxNoteLength = 2000 // keep in sync with lib/createItem.ts
let maxImages = 10

/// The first kind that fits: Safari page, link, pictures, text. Nil when Instavol can't save any of it.
func choosePayload(_ input: ShareInput) -> SharePayload? {
    if let page = input.page, let url = webURL(page.url) {
        return .link(url: url, title: nonBlank(page.title), text: nonBlank(page.selection).map { shortened($0) })
    }
    if let url = input.url, let link = webURL(url.absoluteString) {
        return .link(url: link, title: nil, text: nil)
    }
    if !input.images.isEmpty {
        return .images(Array(input.images.prefix(maxImages)), missing: input.missingImages)
    }
    guard let text = nonBlank(input.text) else {
        return input.missingImages > 0 ? .images([], missing: input.missingImages) : nil
    }
    if let url = webURL(text) {
        return .link(url: url, title: nil, text: nil)
    }
    return .note(shortened(text))
}

/// Cuts text to what the server accepts. The server counts UTF-16 units; a character is never cut in half.
func shortened(_ text: String, limit: Int = maxNoteLength) -> String {
    guard text.utf16.count > limit else { return text }
    var length = 0
    var end = text.startIndex
    while end < text.endIndex {
        length += text[end].utf16.count
        if length > limit { break }
        end = text.index(after: end)
    }
    return String(text[..<end])
}

private func nonBlank(_ text: String?) -> String? {
    guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
    return trimmed
}

/// Foundation would percent-encode a space, so "https://a.nl and more" has to be refused first.
func webURL(_ text: String) -> URL? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
          let url = URL(string: trimmed),
          ["http", "https"].contains(url.scheme?.lowercased()),
          url.host?.isEmpty == false else { return nil }
    return url
}
