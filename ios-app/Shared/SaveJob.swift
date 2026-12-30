import Foundation

/// Saves what was shared. Running it again after a failure only sends what is not saved yet.
@MainActor
final class SaveJob: ObservableObject {
    enum State: Equatable { case saving, saved, failed(String) }

    @Published private(set) var state: State = .saving

    private let payload: SharePayload
    private let client: Saving
    private let shrink: @Sendable (URL) throws -> Data
    private var remainingImages: [URL] = []
    private var imageCount = 0

    init(payload: SharePayload, client: Saving, shrink: @escaping @Sendable (URL) throws -> Data = { try ImageShrinker.jpeg(from: $0) }) {
        self.payload = payload
        self.client = client
        self.shrink = shrink
        if case .images(let files) = payload {
            remainingImages = files
            imageCount = files.count
        }
    }

    func run() async {
        state = .saving
        do {
            switch payload {
            case .link(let url, let title, let text): try await client.saveLink(url: url, title: title, text: text)
            case .note(let text): try await client.saveNote(text)
            case .images: try await saveImages()
            }
            state = remainingImages.isEmpty ? .saved : .failed(imageSummary(nil))
        } catch {
            state = .failed(imageSummary(error as? ShareError ?? .failed))
        }
    }

    /// One at a time, to spare memory. A picture that fails is skipped; no connection or no access stops the rest.
    private func saveImages() async throws {
        for file in remainingImages {
            do {
                let shrink = shrink
                let jpeg = try await Task.detached { try shrink(file) }.value
                try await client.saveImage(jpeg)
                remainingImages.removeAll { $0 == file }
            } catch let error as ShareError where error == .noConnection || error == .unauthorized {
                throw error
            } catch {
                continue
            }
        }
    }

    /// The error, and for pictures how many did get saved.
    private func imageSummary(_ error: ShareError?) -> String {
        let saved = imageCount - remainingImages.count
        guard saved > 0 else { return (error ?? .failed).message }
        let count = "\(saved) van \(imageCount) foto's bewaard."
        return error.map { "\($0.message) \(count)" } ?? count
    }
}
