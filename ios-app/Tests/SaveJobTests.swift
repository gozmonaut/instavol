import XCTest
@testable import Instavol

private final class FakeClient: Saving {
    var error: ShareError?
    var failAfter = Int.max
    private(set) var links: [URL] = []
    private(set) var notes: [String] = []
    private(set) var images: [String] = []
    /// Of every attempt, also of those that fail.
    private(set) var parts: [PhotoPart?] = []

    private func check() throws {
        if let error, links.count + notes.count + images.count >= failAfter { throw error }
    }

    func saveLink(url: URL, title: String?, text: String?) async throws { try check(); links.append(url) }
    func saveNote(_ text: String) async throws { try check(); notes.append(text) }
    func saveImage(_ jpeg: Data, part: PhotoPart?) async throws {
        parts.append(part)
        try check()
        images.append(String(decoding: jpeg, as: UTF8.self))
    }
}

private final class Unreadable: @unchecked Sendable { var names: Set<String> = [] }

@MainActor
final class SaveJobTests: XCTestCase {
    private let photos = ["1", "2", "3"].map { URL(fileURLWithPath: "/tmp/\($0)") }
    private let client = FakeClient()
    private let unreadable = Unreadable()

    private func job(_ payload: SharePayload) -> SaveJob {
        SaveJob(payload: payload, client: client, shrink: { [unreadable] file in
            if unreadable.names.contains(file.lastPathComponent) { throw ShareError.failed }
            return Data(file.lastPathComponent.utf8)
        })
    }

    func testSavesALinkAndANote() async {
        let link = job(.link(url: URL(string: "https://a.nl")!, title: nil, text: nil))
        XCTAssertEqual(link.state, .saving)
        await link.run()
        XCTAssertEqual(link.state, .saved)
        let note = job(.note("hoi"))
        await note.run()
        XCTAssertEqual(note.state, .saved)
        XCTAssertEqual(client.links.count, 1)
        XCTAssertEqual(client.notes, ["hoi"])
    }

    func testRetryAfterAFailure() async {
        client.error = .noConnection
        client.failAfter = 0
        let note = job(.note("hoi"))
        await note.run()
        XCTAssertEqual(note.state, .failed("Geen verbinding met Instavol."))
        client.error = nil
        await note.run()
        XCTAssertEqual(note.state, .saved)
        XCTAssertEqual(client.notes, ["hoi"])
    }

    func testOneUnreadablePhotoDoesNotStopTheRest() async {
        unreadable.names = ["2"]
        let job = job(.images(photos))
        await job.run()
        XCTAssertEqual(client.images, ["1", "3"])
        XCTAssertEqual(job.state, .failed("2 van 3 foto's bewaard."))
        unreadable.names = []
        await job.run()
        XCTAssertEqual(client.images, ["1", "3", "2"])
        XCTAssertEqual(job.state, .saved)
    }

    func testLosingTheConnectionStopsAndSaysHowManyAreSaved() async {
        client.error = .noConnection
        client.failAfter = 1
        let job = job(.images(photos))
        await job.run()
        XCTAssertEqual(client.images, ["1"])
        XCTAssertEqual(job.state, .failed("Geen verbinding met Instavol. 1 van 3 foto's bewaard."))
    }

    func testPhotosSharedTogetherBecomeOneItem() async {
        await job(.images(photos)).run()
        XCTAssertEqual(client.parts.count, 3)
        XCTAssertEqual(Set(client.parts.map { $0?.itemId }).count, 1)
        XCTAssertNotNil(client.parts[0])
        XCTAssertEqual(Set(client.parts.map { $0?.photoId }).count, 3)
    }

    func testASinglePhotoIsAnItemOfItsOwn() async {
        await job(.images(Array(photos.prefix(1)))).run()
        XCTAssertEqual(client.parts, [nil])
    }

    func testRetryingSendsTheSamePhotoOfTheSameItem() async {
        client.error = .noConnection
        client.failAfter = 1
        let job = job(.images(photos))
        await job.run()
        client.error = nil
        await job.run()
        XCTAssertEqual(job.state, .saved)
        XCTAssertEqual(client.parts.count, 4)
        XCTAssertEqual(client.parts[2], client.parts[1])
        XCTAssertEqual(Set(client.parts.map { $0?.itemId }).count, 1)
    }

    func testRevokedTokenStopsAtTheFirstPhoto() async {
        client.error = .unauthorized
        client.failAfter = 0
        let job = job(.images(photos))
        await job.run()
        XCTAssertEqual(job.state, .failed("Koppeling verlopen. Log in de app uit en weer in."))
    }

    func testPhotosThatNeverLoadedAreReported() async {
        let job = job(.images(Array(photos.prefix(2)), missing: 1))
        await job.run()
        XCTAssertEqual(job.state, .failed("2 van 3 foto's bewaard.", canRetry: false))
        let none = SaveJob(payload: .images([], missing: 1), client: client)
        await none.run()
        XCTAssertEqual(none.state, .failed("Bewaren is niet gelukt.", canRetry: false))
    }

    func testNoPhotoReadable() async {
        unreadable.names = ["1", "2", "3"]
        let job = job(.images(photos))
        await job.run()
        XCTAssertEqual(job.state, .failed("Bewaren is niet gelukt."))
    }
}
