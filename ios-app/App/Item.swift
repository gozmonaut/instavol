import Foundation

struct Note: Decodable, Hashable {
    let id: String
    let text: String
    let createdAt: String
}

/// A saved link, note or picture, as /api/links gives it.
struct Item: Decodable, Identifiable, Hashable {
    let id: String
    let kind: String
    let url: String?
    let title: String?
    let status: String
    let summary: String?
    let category: String?
    let tags: [String]
    let notes: [Note]
    let imageUrl: String?
    /// All photos of a collage, in order; empty for anything else.
    var photoUrls: [String]? = nil
    let errorMessage: String?
    let readingMinutes: Int?
    let createdAt: Date

    var host: String? { url.flatMap { URL(string: $0)?.host() } }

    /// What to call the item; uploaded pictures and loose notes have no url.
    var name: String {
        if let title, !title.isEmpty { return title }
        return host ?? url ?? (kind == "image" ? "Afbeelding" : "Notitie")
    }

    /// A picture of your own has a path on Instavol, the picture of a page a full address.
    func imageURL(base: URL) -> URL? {
        imageUrl.flatMap { URL(string: $0, relativeTo: base)?.absoluteURL }
    }

    /// Every picture: the photos of a collage, or the one picture, or none (itemPhotos in lib/photos.ts).
    func photoURLs(base: URL) -> [URL] {
        guard let photoUrls, !photoUrls.isEmpty else { return [imageURL(base: base)].compactMap { $0 } }
        return photoUrls.compactMap { URL(string: $0, relativeTo: base)?.absoluteURL }
    }
}
