import XCTest
@testable import Instavol

final class ReaderPrefsTests: XCTestCase {
    /// The same JSON as the web reader keeps (app/components/ReaderSettings.tsx).
    func testReadsTheWebSettingsAndKeepsWhatTheAppDoesNotUse() {
        var prefs = ReaderPrefs(json: #"{"size":3,"font":"sans","leading":"loose","bold":true,"theme":"sepia"}"#)
        XCTAssertEqual(prefs.scale, 1.3)
        XCTAssertEqual(prefs.font, .sans)
        XCTAssertEqual(prefs.leading, .loose)
        XCTAssertTrue(prefs.bold)

        prefs.font = .legible
        XCTAssertTrue(prefs.json.contains(#""theme":"sepia""#))
        XCTAssertEqual(ReaderPrefs(json: prefs.json), prefs)
    }

    func testAnythingUnreadableGivesTheDefaults() {
        let prefs = ReaderPrefs(json: "onzin")
        XCTAssertEqual(prefs.scale, 1)
        XCTAssertEqual(prefs.font, .serif)
        XCTAssertEqual(prefs.leading, .normal)
        XCTAssertFalse(prefs.bold)
        XCTAssertEqual(ReaderPrefs(json: #"{"size":99,"font":"comic"}"#), prefs)
    }
}

final class ReaderSizeStepTests: XCTestCase {
    func testTheStepsAreSmallAndAnEarlierChoiceKeepsItsSize() {
        let steps = ReaderPrefs.sizes
        XCTAssertTrue(zip(steps, steps.dropFirst()).allSatisfy { $1 - $0 <= 0.13 })
        XCTAssertEqual(ReaderPrefs(json: #"{"size":2}"#).scale, 1.15)
        XCTAssertEqual(ReaderPrefs(json: ReaderPrefs(json: #"{"size":2}"#).json).scale, 1.15)
        XCTAssertEqual(ReaderPrefs(json: #"{"step":6,"size":0}"#).scale, 1.3)
    }
}
