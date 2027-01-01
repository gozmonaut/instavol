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

    private let source: any ItemSource
    /// Only the answer to the latest request counts.
    private var latest = 0

    init(source: any ItemSource) {
        self.source = source
    }

    func load() async {
        latest += 1
        let request = latest
        do {
            let items = try await source.items(query)
            // Before the items are shown: that can cancel the task that is asking.
            let categories = try? await source.categories()
            guard request == latest else { return }
            self.items = items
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
}
