import XCTest

/// The JSON that the app's debug-only TestScenario reads. No test uses live services or the real date.
struct Scenario: Encodable {
    struct Position: Encodable {
        var lat = 0.0
        var lon = 0.0
        var accuracy = 10.0
        var failure: String?

        static let kamppi = Position(lat: 60.1688, lon: 24.9316)
        static let lapland = Position(lat: 68.9, lon: 27.03)
        static let berlin = Position(lat: 52.52, lon: 13.4)
        static func failing(_ reason: String) -> Position { Position(failure: reason) }
    }

    struct Address: Encodable {
        var title: String
        var subtitle: String
        var lat: Double
        var lon: Double
    }

    /// Monday 4 January 2027, 12:00 in Helsinki: an ordinary working day.
    var now = "2027-01-04T10:00:00Z"
    var positions = [Position.kamppi]
    var addresses = [
        Address(title: "Hämeenkatu 10", subtitle: "Tampere, Finland", lat: 61.4981, lon: 23.7664),
        // MapKit can return the same address twice.
        Address(title: "Hämeenkatu 10", subtitle: "Tampere, Finland", lat: 61.4982, lon: 23.7665),
        Address(title: "Kampinkuja 2", subtitle: "Helsinki, Finland", lat: 60.1688, lon: 24.9316),
    ]
    var failOnce: [String] = []
    var isOnline = true
    var dataFailsOnce = false
    var pharmacies = try! String(
        contentsOf: Bundle(for: AppTestCase.self).url(forResource: "pharmacies-fixture", withExtension: "json")!, encoding: .utf8
    )
}

@MainActor
class AppTestCase: XCTestCase {
    let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func launch(_ scenario: Scenario = Scenario(), language: String = "en", textSize: String? = nil) {
        let json = try! JSONEncoder().encode(scenario)
        app.launchEnvironment["TEST_SCENARIO"] = String(decoding: json, as: UTF8.self)
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language == "en" ? "en_FI" : "\(language)_FI"]
        if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launch()
    }

    var cards: XCUIElementQuery { app.descendants(matching: .any).matching(identifier: "pharmacy") }
    var pins: XCUIElementQuery { app.descendants(matching: .any).matching(identifier: "pin") }
    var suggestions: XCUIElementQuery { app.descendants(matching: .any).matching(identifier: "suggestion") }

    func locate() { app.buttons["Use my location"].firstMatch.tap() }

    func search(_ text: String) {
        let field = app.searchFields.firstMatch
        XCTAssert(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(text)
    }

    func assertText(_ part: String, file: StaticString = #filePath, line: UInt = #line) {
        let element = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
        XCTAssert(element.waitForExistence(timeout: 5), "“\(part)” is not on screen", file: file, line: line)
    }

    func assertFirstCard(contains part: String, file: StaticString = #filePath, line: UInt = #line) {
        let first = cards.firstMatch
        let found = NSPredicate(format: "label CONTAINS %@", part)
        let result = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: found, object: first)], timeout: 5)
        XCTAssertEqual(result, .completed, "First card: \(first.exists ? first.label : "missing")", file: file, line: line)
    }

    func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
