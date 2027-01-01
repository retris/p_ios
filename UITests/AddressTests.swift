import XCTest

final class AddressTests: AppTestCase {
    func testSearchesSeveralTimesInARow() {
        launch()
        search("Hämeenkatu")
        XCTAssert(suggestions.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(suggestions.count, 1, "The same address must be listed once")
        suggestions.firstMatch.tap()
        assertText("Near Hämeenkatu 10, Tampere")
        assertFirstCard(contains: "Tampere")

        locate()
        assertText("Near your location")
        assertFirstCard(contains: "Helsinki")

        search("Hämeenkatu 10\n")
        assertFirstCard(contains: "Tampere")

        search("Kampinkuja")
        suggestions.firstMatch.tap()
        assertText("Near Kampinkuja 2, Helsinki")
        assertFirstCard(contains: "Helsinki")
    }

    func testReturnKeyPicksTheBestSuggestion() {
        launch()
        // Typed in one go, so Return comes before the suggestions do.
        search("Kampinkuja 2\n")
        assertText("Near Kampinkuja 2, Helsinki")
    }

    func testSaysWhenNoAddressMatches() {
        launch()
        search("Xyzzy")
        assertText("No address found")
    }

    func testRetriesAFailedSearch() {
        launch(Scenario(failOnce: ["Hämeenkatu"]))
        search("Hämeenkatu")
        assertText("isn’t working")
        app.buttons["Try again"].tap()
        XCTAssert(suggestions.firstMatch.waitForExistence(timeout: 5))
    }

    func testRetriesWhenThePositionOfAnAddressFails() {
        launch(Scenario(failOnce: ["Hämeenkatu 10, Tampere"]))
        search("Hämeenkatu")
        suggestions.firstMatch.tap()
        assertText("isn’t working")
        app.buttons["Try again"].tap()
        assertFirstCard(contains: "Tampere")
        XCTAssertFalse(app.buttons["Try again"].exists)
    }

    func testOfflineTheListWorksAndSearchExplains() {
        launch(Scenario(isOnline: false))
        assertText("You’re offline")
        locate()
        assertFirstCard(contains: "Helsinki")
        search("Hämeenkatu")
        assertText("needs an internet connection")
    }
}
