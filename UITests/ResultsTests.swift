import XCTest

final class ResultsTests: AppTestCase {
    func testFiltersToOpenPharmacies() {
        launch()
        locate()
        app.descendants(matching: .any)["Open now only"].firstMatch.tap()
        assertFirstCard(contains: "Nearest open")
        for card in cards.allElementsBoundByIndex {
            XCTAssert(card.label.contains("Open, ") || card.label.contains("Open · "), card.label)
        }
    }

    func testExplainsWhenNothingIsOpen() {
        // Lapland at night: Helsinki has a pharmacy that never closes.
        launch(Scenario(now: "2027-01-04T01:00:00Z", positions: [.lapland]))
        locate()
        assertFirstCard(contains: "Nearest")
        app.descendants(matching: .any)["Open now only"].firstMatch.tap()
        assertText("can be confirmed as open")
        app.buttons["Show all"].tap()
        assertFirstCard(contains: "Nearest")
    }

    func testMakesNoClaimOnAHoliday() {
        launch(Scenario(now: "2027-01-06T10:00:00Z", positions: [.lapland]))
        locate()
        assertFirstCard(contains: "Hours not known")
        assertText("Public holiday or eve")
    }

    func testMapAndListShowTheSamePharmacies() {
        launch()
        locate()
        let first = cards.firstMatch
        XCTAssert(first.waitForExistence(timeout: 5))
        if app.buttons["Map"].exists { app.buttons["Map"].tap() }
        XCTAssert(pins.firstMatch.waitForExistence(timeout: 10))
        let pin = pins.matching(NSPredicate(format: "label BEGINSWITH '4. '")).firstMatch
        XCTAssert(pin.waitForExistence(timeout: 5))
        let label = pin.label
        pin.tap()
        XCTAssert(cards.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch.waitForExistence(timeout: 5))
        XCTAssert(pin.isSelected)
        if app.buttons["List"].exists { app.buttons["List"].tap() }
        assertFirstCard(contains: "1. ")
    }

    func testShowOnMapSelectsThePharmacy() {
        launch()
        locate()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Show on map: '")).firstMatch.tap()
        let pin = pins.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch
        XCTAssert(pin.waitForExistence(timeout: 10))
        XCTAssert(pin.isSelected)
    }

    func testRecoversWhenPharmacyDataFailsToLoad() {
        launch(Scenario(dataFailsOnce: true))
        assertText("could not be loaded")
        app.buttons["Try again"].tap()
        locate()
        assertFirstCard(contains: "Helsinki")
    }

    func testWarnsAboutOldData() {
        launch(Scenario(now: "2027-03-01T10:00:00Z"))
        assertText("over a month old")
    }

    func testFinnishIsTheFallbackLanguage() {
        for language in ["fi", "sv"] {
            launch(language: language)
            app.buttons["Käytä sijaintiani"].tap()
            assertFirstCard(contains: "Lähin")
            assertText("linnuntietä")
        }
    }
}
