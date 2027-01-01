import Foundation
import Observation

@Observable @MainActor
final class ListModel {
    var query = ListQuery()
    private(set) var items: [Item] = []
    private(set) var categories: [String] = []
    private(set) var error: String?
    private(set) var loaded = false
    private(set) var sessionEnded = false
    /// Items an action is running for.
    private(set) var busy: Set<String> = []
    /// Counts the changes made here, so an open reader knows when to load again.
    private(set) var revision: [String: Int] = [:]
    var actionError: String?

    private let source: any ItemStore
    /// Only the answer to the latest request counts.
    private var latest = 0
    /// An answer asked for before a change may still hold the old state.
    private var changes = 0
    private var known: [String: Item] = [:]

    init(source: any ItemStore) {
        self.source = source
    }

    /// The item as last seen, also when a filter no longer lists it.
    func item(_ id: String) -> Item? { known[id] }

    func load() async {
        latest += 1
        let request = latest
        let before = changes
        do {
            let items = try await source.items(query)
            // Before the items are shown: that can cancel the task that is asking.
            let categories = try? await source.categories()
            guard request == latest else { return }
            guard before == changes else { return await load() }
            self.items = items
            for item in items { known[item.id] = item }
            if let categories { self.categories = categories }
            error = nil
            loaded = true
        } catch is CancellationError {
            return
        } catch {
            guard request == latest else { return }
            let failure = error as? APIError ?? .failed
            if failure == .unauthorized {
                sessionEnded = true
            } else {
                self.error = failure.message
                loaded = true
            }
        }
    }

    func update(_ id: String, _ change: ItemChange) async -> Bool {
        await perform(id) { self.replace(try await self.source.update(id, change)) }
    }

    func delete(_ id: String) async -> Bool {
        await perform(id) {
            try await self.source.delete(id)
            self.items.removeAll { $0.id == id }
            self.known[id] = nil
        }
    }

    func reprocess(_ id: String) async {
        _ = await perform(id) { self.replace(try await self.source.reprocess(id)) }
    }

    func setImage(_ id: String, jpeg: Data) async -> Bool {
        await perform(id) { self.replace(try await self.source.setImage(id, jpeg: jpeg)) }
    }

    func removeImage(_ id: String) async -> Bool {
        await perform(id) { self.replace(try await self.source.removeImage(id)) }
    }

    /// All tags; the list on screen may be filtered, so the server is asked.
    func tags() async -> [String] {
        if let tags = try? await source.tags() { return tags }
        return Array(Set(items.flatMap(\.tags))).sorted()
    }

    private func replace(_ item: Item) {
        if let index = items.firstIndex(where: { $0.id == item.id }) { items[index] = item }
        known[item.id] = item
        revision[item.id, default: 0] += 1
    }

    private func perform(_ id: String, _ action: () async throws -> Void) async -> Bool {
        guard !busy.contains(id) else {
            actionError = "Dit item is nog bezig, probeer het zo opnieuw"
            return false
        }
        busy.insert(id)
        defer { busy.remove(id) }
        actionError = nil
        do {
            try await action()
            changes += 1
            if let categories = try? await source.categories() { self.categories = categories }
            return true
        } catch APIError.unauthorized {
            sessionEnded = true
        } catch APIError.noConnection {
            actionError = APIError.noConnection.message
        } catch {
            actionError = "Dat is niet gelukt, probeer het opnieuw"
        }
        return false
    }
}
