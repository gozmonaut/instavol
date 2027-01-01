import Foundation

enum ItemDestination: Equatable {
    case reader(URL), site(URL)
}

/// Notes, pictures and saved articles have a reader view; any other link opens its site.
func destination(for item: Item, baseURL: URL) -> ItemDestination {
    if item.kind == "link", item.readingMinutes == nil,
       let url = item.url.flatMap(URL.init(string:)), url.scheme == "https" || url.scheme == "http" {
        return .site(url)
    }
    return .reader(baseURL.appendingPathComponent("lees").appendingPathComponent(item.id))
}
