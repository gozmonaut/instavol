import XCTest
@testable import Instavol

final class ShareTextTests: XCTestCase {
    private let saved = ISO8601DateFormatter().date(from: "2026-10-28T15:20:00Z")!

    private func item(kind: String = "link", title: String? = "Frontex", summary: String? = "Kort.",
                      category: String? = "Politiek", status: String = "done", note: String? = nil) -> Item {
        Item(id: "1", kind: kind, url: kind == "link" ? "https://www.tagesschau.de/frontex" : nil, title: title,
             status: status, summary: summary, category: category, tags: [],
             notes: note.map { [Note(id: "n", text: $0, createdAt: "")] } ?? [],
             imageUrl: nil, errorMessage: nil, readingMinutes: nil, createdAt: saved)
    }

    func testALinkSharesTitleDateSummaryAndAddress() {
        XCTAssertEqual(shareText(for: item()).components(separatedBy: "\n"),
                       ["Frontex", "\(rowDate.string(from: saved)) | Politiek", "Kort.", "https://www.tagesschau.de/frontex"])
        XCTAssertEqual(shareText(for: item(title: nil, category: nil, status: "failed")).components(separatedBy: "\n"),
                       [rowDate.string(from: saved), "https://www.tagesschau.de/frontex"])
    }

    func testANoteSharesItsOwnText() {
        XCTAssertEqual(shareText(for: item(kind: "note", title: "Bel de…", note: "Bel de loodgieter")), "Bel de loodgieter")
        XCTAssertEqual(shareText(for: item(kind: "note", title: "Klus", note: "Bel de loodgieter")), "Klus\n\nBel de loodgieter")
        XCTAssertEqual(shareText(for: item(kind: "image", title: "Afbeelding 13 nov. 2026")), "")
    }

    func testEveryPromptCarriesTheDetails() {
        for focus in ResearchFocus.allCases {
            let prompt = researchPrompt(item(), focus: focus, savedOn: "28 okt 2026, 16:20")
            for part in ["Titel: Frontex", "Bron: www.tagesschau.de – https://www.tagesschau.de/frontex",
                         "Bewaard op: 28 okt 2026, 16:20 · Categorie: Politiek", "Kort.", "Antwoord in het Nederlands",
                         "Zeg duidelijk wat je zeker weet en wat niet."] {
                XCTAssertTrue(prompt.contains(part), "\(focus.label): \(part)")
            }
        }
    }

    func testEachFocusAsksItsOwnQuestions() {
        func lines(_ focus: ResearchFocus) -> [String] {
            researchPrompt(item(), focus: focus, savedOn: "x").components(separatedBy: "\n")
                .filter { $0.first?.isNumber == true }.map { String($0.prefix { $0 != ":" }) }
        }
        XCTAssertEqual(lines(.factcheck), ["1. Kern", "2. Betrouwbaarheid", "3. Verder lezen"])
        XCTAssertEqual(lines(.achtergrond), ["1. Kern", "2. Context", "3. Wat is er sindsdien gebeurd", "4. Verder lezen"])
        XCTAssertEqual(lines(.perspectieven), ["1. Kern", "2. Andere perspectieven", "3. Verder lezen"])
        XCTAssertEqual(lines(.alles).count, 6)
    }

    func testEmptyFieldsAreLeftOut() {
        let prompt = researchPrompt(item(title: nil, category: nil, status: "failed"), focus: .alles, savedOn: "x")
        XCTAssertFalse(prompt.contains("Titel:"))
        XCTAssertFalse(prompt.contains("Categorie"))
        XCTAssertFalse(prompt.contains("Samenvatting"))
    }
}
