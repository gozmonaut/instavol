import XCTest
@testable import Instavol

final class DateGroupsTests: XCTestCase {
    // The cases of tests/dateGroups.test.ts. Times without a zone are Amsterdam winter time.
    private func date(_ value: String) -> Date {
        ISO8601DateFormatter().date(from: value.hasSuffix("Z") ? value : "\(value):00+01:00")!
    }

    private lazy var now = date("2026-10-28T09:00:00Z") // Wednesday, 10:00 in Amsterdam

    func testLabels() {
        let cases = [
            ("2026-10-28T00:05", "Vandaag"), ("2026-10-27T23:55", "Gisteren"), ("2026-10-27T00:00", "Gisteren"),
            ("2026-10-26T00:00", "Eerder deze week"), ("2026-10-25T23:55", "Vorige week"),
            ("2026-10-19T00:00", "Vorige week"), ("2026-10-18T12:00", "Eerder deze maand"),
            ("2026-10-01T12:00", "Eerder deze maand"), ("2026-09-30T12:00", "September"),
            ("2026-01-15T12:00", "Januari"), ("2025-12-31T12:00", "December 2025"),
        ]
        for (value, label) in cases {
            XCTAssertEqual(dateGroupLabel(date(value), now: now), label, value)
        }
    }

    func testWeeksStartOnMonday() {
        let cases = [
            ("2026-11-01T12:00", "2026-10-26T12:00", "Eerder deze week"),
            ("2026-11-01T12:00", "2026-10-25T12:00", "Vorige week"),
            ("2026-11-01T12:00", "2026-10-18T12:00", "Oktober"),
            ("2026-11-02T12:00", "2026-10-31T12:00", "Vorige week"),
            ("2026-11-02T12:00", "2026-10-26T12:00", "Vorige week"),
            ("2026-11-02T12:00", "2026-10-25T12:00", "Oktober"),
        ]
        for (today, value, label) in cases {
            XCTAssertEqual(dateGroupLabel(date(value), now: date(today)), label, "\(value) on \(today)")
        }
    }

    func testAmsterdamDaysAndTheNearFuture() {
        XCTAssertEqual(dateGroupLabel(date("2026-10-27T23:30:00Z"), now: now), "Vandaag")
        XCTAssertEqual(dateGroupLabel(date("2026-10-28T09:05:00Z"), now: now), "Vandaag")
    }

    func testGroupsConsecutiveItemsInOrder() {
        let items = [("a", "2026-10-28T08:00"), ("b", "2026-10-28T07:00"), ("c", "2026-10-27T12:00"),
                     ("d", "2026-08-01T12:00")].map { sample($0.0, createdAt: date($0.1)) }
        let groups = groupByDate(items, now: now)
        XCTAssertEqual(groups.map(\.label), ["Vandaag", "Gisteren", "Augustus"])
        XCTAssertEqual(groups.map { $0.items.map(\.id) }, [["a", "b"], ["c"], ["d"]])
    }
}

func sample(_ id: String, kind: String = "link", url: String? = "https://a.example",
            readingMinutes: Int? = nil, createdAt: Date = Date()) -> Item {
    Item(id: id, kind: kind, url: url, title: id, status: "done", summary: nil, category: nil, tags: [], notes: [],
         imageUrl: nil, errorMessage: nil, readingMinutes: readingMinutes, createdAt: createdAt)
}
