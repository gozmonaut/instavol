import XCTest
@testable import Instavol

/// Answers every request of the test session, and keeps the last request.
final class StubProtocol: URLProtocol {
    static var answer: Result<(Int, String), URLError> = .success((201, "{}"))
    static var request: URLRequest?
    static var body = Data()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        Self.request = request
        Self.body = Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 {
                Self.body.append(buffer, count: count)
            }
            stream.close()
        }
        switch Self.answer {
        case .success(let (status, text)):
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(text.utf8))
            client?.urlProtocolDidFinishLoading(self)
        case .failure(let error):
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
}

final class ShareClientTests: XCTestCase {
    private let page = URL(string: "https://a.nl/?q=1")!
    private var client: ShareClient!

    override func setUp() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        StubProtocol.answer = .success((201, "{}"))
        client = ShareClient(baseURL: URL(string: "https://instavol.example")!, token: "geheim",
                             session: URLSession(configuration: configuration))
    }

    private func sentJSON() throws -> [String: String] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: StubProtocol.body) as? [String: String])
    }

    func testLinkRequest() async throws {
        try await client.saveLink(url: page, title: "A", text: "hoi")
        let request = try XCTUnwrap(StubProtocol.request)
        XCTAssertEqual(request.url?.absoluteString, "https://instavol.example/api/share")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer geheim")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.timeoutInterval, 20)
        XCTAssertEqual(try sentJSON(), ["url": "https://a.nl/?q=1", "title": "A", "text": "hoi"])
    }

    func testLinkWithoutTitleAndText() async throws {
        try await client.saveLink(url: page, title: nil, text: nil)
        XCTAssertEqual(try sentJSON(), ["url": "https://a.nl/?q=1"])
    }

    func testNoteHasNoURL() async throws {
        try await client.saveNote("Één \"regel\"")
        XCTAssertEqual(try sentJSON(), ["text": "Één \"regel\""])
    }

    func testImageIsAFormUpload() async throws {
        try await client.saveImage(Data("JPEGDATA".utf8), part: nil)
        let type = try XCTUnwrap(StubProtocol.request?.value(forHTTPHeaderField: "Content-Type"))
        let boundary = try XCTUnwrap(type.components(separatedBy: "multipart/form-data; boundary=").last)
        let expected = "--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"afbeelding.jpg\"\r\n"
            + "Content-Type: image/jpeg\r\n\r\nJPEGDATA\r\n--\(boundary)--\r\n"
        XCTAssertEqual(String(decoding: StubProtocol.body, as: UTF8.self), expected)
    }

    func testAPhotoOfACollageCarriesItsIds() async throws {
        let part = PhotoPart(itemId: UUID(), photoId: UUID())
        try await client.saveImage(Data("JPEGDATA".utf8), part: part)
        let body = String(decoding: StubProtocol.body, as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"itemId\"\r\n\r\n\(part.itemId.uuidString.lowercased())\r\n--"))
        XCTAssertTrue(body.contains("name=\"photoId\"\r\n\r\n\(part.photoId.uuidString.lowercased())\r\n--"))
        XCTAssertTrue(body.contains("name=\"file\"; filename=\"afbeelding.jpg\""))
    }

    func testAnswersBecomeErrors() async {
        let cases: [(Result<(Int, String), URLError>, ShareError)] = [
            (.success((400, #"{"error":"Invalid url"}"#)), .rejected),
            (.success((401, #"{"error":"Unauthorized"}"#)), .unauthorized),
            (.success((500, "<html>")), .failed),
            (.failure(URLError(.notConnectedToInternet)), .noConnection),
            (.failure(URLError(.timedOut)), .noConnection),
        ]
        for (answer, expected) in cases {
            StubProtocol.answer = answer
            do {
                try await client.saveNote("x")
                XCTFail("\(expected) expected")
            } catch {
                XCTAssertEqual(error as? ShareError, expected)
            }
        }
    }

    func testMessages() {
        XCTAssertEqual(ShareError.noConnection.message, "Geen verbinding met Instavol.")
        XCTAssertEqual(ShareError.unauthorized.message, "Koppeling verlopen. Log in de app uit en weer in.")
        XCTAssertEqual(ShareError.rejected.message, "Dit kan Instavol niet bewaren.")
        XCTAssertEqual(ShareError.failed.message, "Bewaren is niet gelukt.")
    }
}
