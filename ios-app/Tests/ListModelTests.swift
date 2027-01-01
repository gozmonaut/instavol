import XCTest
@testable import Instavol

@MainActor
private final class FakeSource: ItemStore {
    var answers: [String: Result<[Item], APIError>] = [:]
    /// Searches that wait until `release` is called.
    var held: Set<String> = []
    private var waiting: [String: CheckedContinuation<Void, Never>] = [:]

    func items(_ query: ListQuery) async throws -> [Item] {
        if held.contains(query.q) {
            await withCheckedContinuation { waiting[query.q] = $0 }
        }
        return try answers[query.q, default: .success([])].get()
    }

    var onCategories: () -> Void = {}

    func categories() async throws -> [String] {
        onCategories()
        return ["Tech"]
    }

    /// What the next actions answer with.
    var failure: APIError?
    var changed = sample("a")
    var holdsReprocess = false
    private(set) var reprocessed = 0

    private func act() throws {
        if let failure { throw failure }
    }

    func update(_ id: String, _ change: ItemChange) async throws -> Item { try act(); return changed }
    func delete(_ id: String) async throws { try act() }
    func reprocess(_ id: String) async throws -> Item {
        reprocessed += 1
        if holdsReprocess {
            await withCheckedContinuation { waiting["reprocess"] = $0 }
        }
        try act()
        return changed
    }
    func setImage(_ id: String, jpeg: Data) async throws -> Item { try act(); return changed }
    func removeImage(_ id: String) async throws -> Item { try act(); return changed }
    func tags() async throws -> [String] { try act(); return ["van de server"] }

    func isWaiting(_ q: String) -> Bool { waiting[q] != nil }

    func release(_ q: String) { waiting.removeValue(forKey: q)?.resume() }
}

@MainActor
final class ListModelTests: XCTestCase {
    private var source: FakeSource!
    private var model: ListModel!

    override func setUp() async throws {
        source = FakeSource()
        model = ListModel(source: source)
    }

    func testALateAnswerDoesNotReplaceANewerOne() async {
        source.answers = ["a": .success([sample("oud")]), "ab": .success([sample("nieuw")])]
        source.held = ["a"]
        model.query.q = "a"
        let slow = Task { await model.load() }
        while !source.isWaiting("a") { await Task.yield() }

        model.query.q = "ab"
        await model.load()
        source.release("a")
        await slow.value

        XCTAssertEqual(model.items.map(\.id), ["nieuw"])
    }

    func testWithoutConnectionTheListStays() async {
        source.answers[""] = .success([sample("a")])
        await model.load()
        XCTAssertTrue(model.loaded)
        XCTAssertEqual(model.categories, ["Tech"])

        source.answers[""] = .failure(.noConnection)
        await model.load()
        XCTAssertEqual(model.items.map(\.id), ["a"])
        XCTAssertEqual(model.error, "Geen verbinding met Instavol.")
        XCTAssertFalse(model.sessionEnded)

        source.answers[""] = .success([])
        await model.load()
        XCTAssertNil(model.error)
    }

    func testCategoriesAreThereWhenTheItemsAppear() async {
        source.answers[""] = .success([sample("a")])
        var shownTooEarly = false
        source.onCategories = { shownTooEarly = !self.model.items.isEmpty }
        await model.load()
        XCTAssertFalse(shownTooEarly)
    }

    func testAnEndedSessionIsReported() async {
        source.answers[""] = .failure(.unauthorized)
        await model.load()
        XCTAssertTrue(model.sessionEnded)
    }

    private func loadTwo() async {
        source.answers[""] = .success([sample("a"), sample("b")])
        await model.load()
    }

    func testAChangeReplacesTheItemInPlace() async {
        await loadTwo()
        source.changed = sample("a", kind: "note")
        let saved = await model.update("a", ItemChange(title: "x"))
        XCTAssertTrue(saved)
        XCTAssertEqual(model.items.map(\.id), ["a", "b"])
        XCTAssertEqual(model.items[0].kind, "note")
        XCTAssertEqual(model.item("a")?.kind, "note")
        XCTAssertEqual(model.revision["a"], 1)
    }

    func testAnOlderAnswerDoesNotBringADeletedItemBack() async {
        await loadTwo()
        source.held = [""]
        let slow = Task { await model.load() }
        while !source.isWaiting("") { await Task.yield() }

        let deleted = await model.delete("a")
        XCTAssertTrue(deleted)
        // The slow answer is from before the delete; the model asks again.
        source.held = []
        source.answers[""] = .success([sample("b")])
        source.release("")
        await slow.value

        XCTAssertEqual(model.items.map(\.id), ["b"])
    }

    func testAFailedActionChangesNothing() async {
        await loadTwo()
        source.failure = .failed
        var saved = await model.delete("a")
        XCTAssertFalse(saved)
        XCTAssertEqual(model.items.count, 2)
        XCTAssertEqual(model.actionError, "Dat is niet gelukt, probeer het opnieuw")

        source.failure = .noConnection
        saved = await model.update("a", ItemChange(title: "x"))
        XCTAssertEqual(model.actionError, "Geen verbinding met Instavol.")
        XCTAssertFalse(model.sessionEnded)

        source.failure = .unauthorized
        saved = await model.update("a", ItemChange(title: "x"))
        XCTAssertFalse(saved)
        XCTAssertTrue(model.sessionEnded)
    }

    func testReprocessingDoesNotStartTwice() async {
        await loadTwo()
        source.holdsReprocess = true
        let first = Task { await model.reprocess("a") }
        while !source.isWaiting("reprocess") { await Task.yield() }
        XCTAssertTrue(model.busy.contains("a"))
        await model.reprocess("a")
        source.release("reprocess")
        await first.value
        XCTAssertEqual(source.reprocessed, 1)
        XCTAssertTrue(model.busy.isEmpty)
    }

    func testAnActionOnABusyItemSaysSo() async {
        await loadTwo()
        source.holdsReprocess = true
        let first = Task { await model.reprocess("a") }
        while !source.isWaiting("reprocess") { await Task.yield() }

        let deleted = await model.delete("a")
        XCTAssertFalse(deleted)
        XCTAssertEqual(model.actionError, "Dit item is nog bezig, probeer het zo opnieuw")
        source.release("reprocess")
        await first.value
    }

    func testTagsComeFromTheServer() async {
        let tags = await model.tags()
        XCTAssertEqual(tags, ["van de server"])
    }
}
