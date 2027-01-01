import XCTest

final class LocationTests: AppTestCase {
    func testListsTheNearestPharmacies() {
        launch()
        XCTAssertFalse(cards.firstMatch.exists, "Nothing may happen before the tap")
        locate()
        assertText("Near your location")
        assertFirstCard(contains: "Nearest")
        XCTAssert(cards.firstMatch.label.contains("1. "))
        XCTAssert(cards.firstMatch.label.contains("Open"))
        assertText("straight line")
    }

    func testDeniedOffersSettingsAndAddressSearch() {
        launch(Scenario(positions: [.failing("denied")]))
        locate()
        assertText("Location access is blocked")
        XCTAssert(app.buttons["Open Settings"].isHittable)
        app.buttons["Search by address"].tap()
        XCTAssert(app.searchFields.firstMatch.waitForExistence(timeout: 5))
        assertText("at least three characters")
    }

    func testRestrictedDoesNotOfferSettings() {
        launch(Scenario(positions: [.failing("restricted")]))
        locate()
        assertText("restricted on this device")
        XCTAssertFalse(app.buttons["Open Settings"].exists)
    }

    func testRetriesAfterASlowOrMissingPosition() {
        launch(Scenario(positions: [.failing("timeout"), .failing("unavailable"), .kamppi]))
        locate()
        assertText("took too long")
        app.buttons["Try again"].tap()
        assertText("could not be found")
        app.buttons["Try again"].tap()
        assertFirstCard(contains: "Helsinki")
        XCTAssertFalse(app.buttons["Try again"].exists)
    }

    func testAddressWinsWhileStillLocating() {
        launch(Scenario(positions: [.failing("never")]))
        locate()
        assertText("Finding your location")
        search("Hämeenkatu")
        suggestions.firstMatch.tap()
        assertText("Near Hämeenkatu 10, Tampere")
        assertFirstCard(contains: "Tampere")
    }

    func testSaysWhenTheLocationIsApproximate() {
        launch(Scenario(positions: [.init(lat: 60.1688, lon: 24.9316, accuracy: 5000)]))
        locate()
        assertText("approximate (within about 5.0")
        assertFirstCard(contains: "Helsinki")
    }

    func testSaysWhenOutsideFinlandAndRecovers() {
        launch(Scenario(positions: [.berlin, .kamppi]))
        locate()
        assertText("covers Finland only")
        XCTAssertFalse(cards.firstMatch.exists)
        locate()
        assertFirstCard(contains: "Helsinki")
    }
}
