import Foundation

/// Saves what was shared. Running it again after a failure only sends what is not saved yet.
@MainActor
final class SaveJob: ObservableObject {
    enum State: Equatable { case saving, saved, failed(String, canRetry: Bool = true) }

    @Published private(set) var state: State = .saving

    private let payload: SharePayload
    private let client: Saving
    private let shrink: @Sendable (URL) throws -> Data
    private var remainingImages: [URL] = []
    private var missingImages = 0 // never loaded, so trying again is no use
    private var imageCount = 0
    /// Photos shared together become one item; empty for a single photo. Kept, so a retry adds to the same item.
    private var parts: [URL: PhotoPart] = [:]

    init(payload: SharePayload, client: Saving, shrink: @escaping @Sendable (URL) throws -> Data = { try ImageShrinker.jpeg(from: $0) }) {
        self.payload = payload
        self.client = client
        self.shrink = shrink
        if case .images(let files, let missing) = payload {
            remainingImages = files
            missingImages = missing
            imageCount = files.count + missing
            if files.count > 1 {
                let itemId = UUID()
                for file in files { parts[file] = PhotoPart(itemId: itemId, photoId: UUID()) }
            }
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
            if remainingImages.isEmpty, missingImages == 0 {
                state = .saved
            } else {
                state = .failed(imageSummary(nil), canRetry: !remainingImages.isEmpty)
            }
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
                try await client.saveImage(jpeg, part: parts[file])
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
        let saved = imageCount - missingImages - remainingImages.count
        guard saved > 0 else { return (error ?? .failed).message }
        let count = "\(saved) van \(imageCount) foto's bewaard."
        return error.map { "\($0.message) \(count)" } ?? count
    }
}
