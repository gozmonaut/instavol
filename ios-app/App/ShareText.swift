import Foundation

// What "Delen" and "AI-onderzoek" hand to the share sheet; the same texts as the website
// (buildShareText in LinksBrowser.tsx and lib/researchPrompt.ts).

func shareText(for item: Item) -> String {
    guard item.kind == "link" else { return ownShareText(item) }
    let meta = [rowDate.string(from: item.createdAt), item.category].compactMap { $0 }.joined(separator: " | ")
    let summary = item.status == "done" ? item.summary : nil
    return [item.title, meta, summary, item.url].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
}

/// A note is shared as its own text. The name goes on top only when it says more than the first line of the text,
/// and a picture's default name is left out.
private func ownShareText(_ item: Item) -> String {
    let text = item.notes.first?.text ?? ""
    let title = item.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let stem = title.hasSuffix("…") ? String(title.dropLast()) : title
    let redundant = title.isEmpty || (!text.isEmpty && text.hasPrefix(stem))
        || title.range(of: #"^Afbeelding( \d.*)?$"#, options: .regularExpression) != nil
    return [redundant ? "" : title, text].filter { !$0.isEmpty }.joined(separator: "\n\n")
}

private enum Question {
    static let kern = "Kern: wat zijn de belangrijkste beweringen, feiten en cijfers?"
    static let context = "Context: welke achtergrond heb ik nodig (voorgeschiedenis, betrokken partijen, eerdere besluiten)?"
    static let betrouwbaarheid = "Betrouwbaarheid: wat is onderbouwd, wat ontbreekt, en is het stuk eenzijdig?"
    static let perspectieven = "Andere perspectieven: hoe kijken andere partijen, experts of media hiernaar?"
    static let sindsdien = "Wat is er sindsdien gebeurd: is er een vervolg of nieuwer nieuws?"
    static let lezen = "Verder lezen: 3 à 5 betrouwbare bronnen, met link."
}

enum ResearchFocus: CaseIterable {
    case achtergrond, factcheck, perspectieven, alles

    var label: String {
        switch self {
        case .achtergrond: "Achtergrond"
        case .factcheck: "Factcheck"
        case .perspectieven: "Andere perspectieven"
        case .alles: "Alles"
        }
    }

    fileprivate var questions: [String] {
        switch self {
        case .achtergrond: [Question.kern, Question.context, Question.sindsdien, Question.lezen]
        case .factcheck: [Question.kern, Question.betrouwbaarheid, Question.lezen]
        case .perspectieven: [Question.kern, Question.perspectieven, Question.lezen]
        case .alles: [Question.kern, Question.context, Question.betrouwbaarheid, Question.perspectieven,
                      Question.sindsdien, Question.lezen]
        }
    }
}

/// Prompt to paste into Claude for researching a saved article further.
func researchPrompt(_ item: Item, focus: ResearchFocus, savedOn: String) -> String {
    let category = item.category.map { " · Categorie: \($0)" } ?? ""
    let details = [
        item.title.flatMap { $0.isEmpty ? nil : "Titel: \($0)" },
        item.url.map { "Bron: \(item.host ?? $0) – \($0)" },
        "Bewaard op: \(savedOn)\(category)",
        item.status == "done" ? item.summary.map { "Samenvatting (automatisch gemaakt, kan onvolledig zijn):\n\($0)" } : nil,
    ].compactMap { $0 }

    let lines = ["Ik wil dit artikel verder onderzoeken.", ""] + details
        + ["", "Open het artikel via de link als je dat kunt, en help me met:"]
        + focus.questions.enumerated().map { "\($0.offset + 1). \($0.element)" }
        + ["",
           "Antwoord in het Nederlands, ook als het artikel in een andere taal is.",
           "Zeg duidelijk wat je zeker weet en wat niet. Kun je de pagina niet openen,",
           "zeg dat dan en werk met de samenvatting hierboven."]
    return lines.joined(separator: "\n")
}
