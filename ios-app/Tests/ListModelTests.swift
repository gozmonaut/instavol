import XCTest
@testable import Instavol

@MainActor
private final class FakeSource: ItemSource {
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
}
