import Foundation

/// The tags that match the typed text, best match first; equally good matches keep their order.
/// The same as matchTags in app/components/LinksBrowser.tsx.
func matchTags(_ tags: [String], typed: String) -> [String] {
    let locale = Locale(identifier: "nl")
    let query = typed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: locale)
    guard !query.isEmpty else { return tags }
    let separators = CharacterSet.whitespaces.union(CharacterSet(charactersIn: "-_/."))

    func rank(_ tag: String) -> Int? {
        if tag == query { return 0 }
        if tag.hasPrefix(query) { return 1 }
        if tag.components(separatedBy: separators).contains(where: { $0.hasPrefix(query) }) { return 2 }
        return tag.contains(query) ? 3 : nil
    }

    return tags.enumerated()
        .compactMap { index, tag in rank(tag.lowercased(with: locale)).map { (rank: $0, index: index, tag: tag) } }
        .sorted { ($0.rank, $0.index) < ($1.rank, $1.index) }
        .map(\.tag)
}
