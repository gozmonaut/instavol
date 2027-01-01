import XCTest
@testable import Instavol

/// A cookie store in memory, in place of the web view's.
@MainActor
final class FakeJar: CookieJar {
    var cookies: [HTTPCookie] = []

    func all() async -> [HTTPCookie] { cookies }

    func set(_ cookie: HTTPCookie) async {
        await remove(cookie)
        cookies.append(cookie)
    }

    func remove(_ cookie: HTTPCookie) async {
        cookies.removeAll { $0.name == cookie.name && $0.domain == cookie.domain && $0.path == cookie.path }
    }

    func add(_ name: String, _ value: String, domain: String) {
        cookies.append(HTTPCookie(properties: [.name: name, .value: value, .domain: domain, .path: "/", .secure: "TRUE"])!)
    }
}

let itemsJSON = #"""
{"links":[
{"id":"a","kind":"link","url":"https://www.voorbeeld.nl/x","title":null,"status":"done","summary":"S","category":"Tech",
 "tags":["swift"],"notes":[{"id":"n","text":"T","createdAt":"2027-01-01T10:00:00.000Z"}],"imageUrl":"https://cdn.example/p.jpg",
 "errorMessage":null,"readingMinutes":4,"createdAt":"2027-01-01T10:00:00.123Z"},
{"id":"b","kind":"note","url":null,"title":null,"status":"done","summary":null,"category":null,"tags":[],"notes":[],
 "imageUrl":null,"errorMessage":null,"readingMinutes":null,"createdAt":"2027-01-01T09:00:00Z"},
{"id":"c","kind":"image","url":null,"title":"","status":"done","summary":null,"category":null,"tags":[],"notes":[],
 "imageUrl":"/api/links/c/image?v=1","errorMessage":null,"readingMinutes":null,"createdAt":"2027-01-01T08:00:00Z"}
]}
"""#

@MainActor
final class APIClientTests: XCTestCase {
    private let base = URL(string: "https://instavol.example")!
    private var jar: FakeJar!
    private var client: APIClient!

    override func setUp() async throws {
        jar = FakeJar()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        client = APIClient(baseURL: base, session: URLSession(configuration: configuration),
                           cookies: SessionCookies(web: jar, baseURL: base))
        StubProtocol.answer = .success((200, itemsJSON))
        StubProtocol.request = nil
    }

    private func assertFails(_ expected: APIError, line: UInt = #line) async {
        do {
            _ = try await client.items(ListQuery())
            XCTFail("expected an error", line: line)
        } catch {
            XCTAssertEqual(error as? APIError, expected, line: line)
        }
    }

    func testAsksForTheListWithOnlyTheFiltersThatAreSet() async throws {
        _ = try await client.items(ListQuery())
        XCTAssertEqual(StubProtocol.request?.url?.absoluteString, "https://instavol.example/api/links")

        _ = try await client.items(ListQuery(q: "a&b+c d", category: "Tech", tag: nil))
        XCTAssertEqual(StubProtocol.request?.url?.absoluteString,
                       "https://instavol.example/api/links?q=a%26b%2Bc%20d&category=Tech")
    }

    func testReadsItems() async throws {
        let items = try await client.items(ListQuery())
        XCTAssertEqual(items.map(\.id), ["a", "b", "c"])
        XCTAssertEqual(items.map(\.name), ["www.voorbeeld.nl", "Notitie", "Afbeelding"])
        XCTAssertEqual(items[0].notes.map(\.text), ["T"])
        XCTAssertEqual(items[0].createdAt.timeIntervalSince(items[1].createdAt), 3600.123, accuracy: 0.001)
        XCTAssertEqual(items[0].imageURL(base: base)?.absoluteString, "https://cdn.example/p.jpg")
        XCTAssertEqual(items[2].imageURL(base: base)?.absoluteString, "https://instavol.example/api/links/c/image?v=1")
        XCTAssertNil(items[1].imageURL(base: base))
    }

    func testReadsCategories() async throws {
        StubProtocol.answer = .success((200, #"{"categories":["Tech","Eten"]}"#))
        let categories = try await client.categories()
        XCTAssertEqual(categories, ["Tech", "Eten"])
        XCTAssertEqual(StubProtocol.request?.url?.path, "/api/categories")
    }

    func testFailures() async {
        StubProtocol.answer = .success((401, "{}"))
        await assertFails(.unauthorized)
        StubProtocol.answer = .success((500, ""))
        await assertFails(.failed)
        StubProtocol.answer = .success((200, "<html>"))
        await assertFails(.failed)
        StubProtocol.answer = .failure(URLError(.notConnectedToInternet))
        await assertFails(.noConnection)
        XCTAssertEqual(APIError.noConnection.message, "Geen verbinding met Instavol.")
    }

    func testSendsTheSessionOfTheWebViewToInstavolOnly() async throws {
        jar.add("sessie", "abc", domain: "instavol.example")
        jar.add("vreemd", "x", domain: "ander.example")

        _ = try await client.items(ListQuery())
        XCTAssertEqual(StubProtocol.request?.value(forHTTPHeaderField: "Cookie"), "sessie=abc")

        _ = try await client.data(for: URL(string: "https://instavol.example/api/links/c/image")!)
        XCTAssertEqual(StubProtocol.request?.value(forHTTPHeaderField: "Cookie"), "sessie=abc")

        _ = try await client.data(for: URL(string: "https://cdn.example/p.jpg")!)
        XCTAssertNil(StubProtocol.request?.value(forHTTPHeaderField: "Cookie"))
    }
}
