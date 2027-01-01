import SwiftUI

/// The reading settings, shared with the web reader: the cards follow them and so does the article.
struct ReaderPrefs: Equatable {
    static let key = "readerSettings"
    /// The steps of the size slider, as on the website.
    static let sizes: [Double] = [0.85, 0.92, 1, 1.07, 1.15, 1.22, 1.3, 1.4, 1.5, 1.62, 1.75, 1.87, 2]
    /// The wider steps of before; settings saved then hold a place in this list as "size".
    private static let earlierSizes: [Double] = [0.85, 1, 1.15, 1.3, 1.5, 1.75, 2]

    enum Typeface: String, CaseIterable {
        case serif, sans, legible
        var label: String { self == .serif ? "Krant" : self == .sans ? "Zonder" : "Leesbaar" }
    }

    enum Leading: String, CaseIterable {
        case tight, normal, loose
        var label: String { self == .tight ? "Krap" : self == .normal ? "Normaal" : "Ruim" }
        var spacing: Double { self == .tight ? 1 : self == .normal ? 4 : 9 }
    }

    var size = 2
    var font = Typeface.serif
    var leading = Leading.normal
    var bold = false
    /// What only the web reader uses (width, background); kept so saving here does not lose it.
    private var others: [String: String] = [:]

    init(json: String) {
        guard let object = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any] else { return }
        if let value = object["step"] as? Int, Self.sizes.indices.contains(value) {
            size = value
        } else if let value = object["size"] as? Int, Self.earlierSizes.indices.contains(value),
                  let place = Self.sizes.firstIndex(of: Self.earlierSizes[value]) {
            size = place
        }
        if let value = (object["font"] as? String).flatMap(Typeface.init) { font = value }
        if let value = (object["leading"] as? String).flatMap(Leading.init) { leading = value }
        bold = object["bold"] as? Bool ?? false
        for name in ["spacing", "width", "theme"] { others[name] = object[name] as? String }
    }

    var scale: Double { Self.sizes[size] }

    var json: String {
        var object: [String: Any] = others
        object["step"] = size
        object["font"] = font.rawValue
        object["leading"] = leading.rawValue
        object["bold"] = bold
        let data = (try? JSONSerialization.data(withJSONObject: object, options: .sortedKeys)) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// Georgia for headlines and Charter for text, like the website; both come with iOS.
    func headline(_ points: Double) -> Font {
        switch font {
        case .serif: .custom("Georgia-Bold", fixedSize: points * scale)
        case .sans: .system(size: points * scale, weight: .bold)
        case .legible: .custom("Verdana-Bold", fixedSize: points * scale)
        }
    }

    func text(_ points: Double) -> Font {
        switch font {
        case .serif: .custom(bold ? "Charter-Bold" : "Charter-Roman", fixedSize: points * scale)
        case .sans: .system(size: points * scale, weight: bold ? .semibold : .regular)
        case .legible: .custom(bold ? "Verdana-Bold" : "Verdana", fixedSize: points * scale)
        }
    }
}
