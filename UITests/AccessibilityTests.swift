import XCTest

final class AccessibilityTests: AppTestCase {
    private let largest = "UICTContentSizeCategoryAccessibilityXXXL"

    /// Contrast is left out: the audit flagged text that measures 9:1, and not the same text every time.
    /// ColourTests calculates it instead. The caller can exclude more, with its reason.
    private func audit(except excluded: XCUIAccessibilityAuditType = []) throws {
        try app.performAccessibilityAudit(for: .all.subtracting(excluded.union(.contrast))) { issue in
            // The filter bar stops growing at the first accessibility size on purpose, to leave room for results.
            if issue.auditType == .dynamicType, issue.element?.label == "Open now only" { return true }
            // Names the element, which the default message leaves out.
            XCTContext.runActivity(named: "\(issue.compactDescription): \(issue.element?.label ?? "?")") { _ in }
            return false
        }
    }

    func testStartAndDenied() throws {
        launch(Scenario(positions: [.failing("denied")]))
        try audit()
        locate()
        assertText("Location access is blocked")
        try audit()
    }

    func testResults() throws {
        launch()
        locate()
        assertFirstCard(contains: "Nearest")
        try audit()
    }

    func testAbout() throws {
        launch()
        app.buttons["About"].tap()
        assertText("OpenStreetMap contributors")
        // The audit reports rows that larger text pushes off the screen. testLargestTextStaysUsable covers them.
        try audit(except: [.dynamicType, .textClipped])
    }

    func testLargestTextStaysUsable() {
        launch(textSize: largest)
        screenshot("largest-start")
        locate()
        assertFirstCard(contains: "Nearest")
        screenshot("largest-list")
        let directions = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Directions: '")).firstMatch
        for _ in 0..<4 where !directions.isHittable { app.swipeUp() }
        XCTAssert(directions.isHittable)
        XCTAssertGreaterThanOrEqual(directions.frame.minX, 0)
        XCTAssertLessThanOrEqual(directions.frame.maxX, app.frame.width)
        screenshot("largest-actions")
        app.buttons["About"].tap()
        let last = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Change language in Settings'")).firstMatch
        for page in 0..<12 where !last.isHittable {
            screenshot("largest-about-\(page)")
            app.swipeUp()
        }
        XCTAssert(last.isHittable)
    }

    func testTouchTargetsAreLargeEnough() {
        launch()
        locate()
        assertFirstCard(contains: "Nearest")
        for name in ["Directions: ", "Call: ", "Website: ", "Show on map: "] {
            let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, name)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44, name)
        }
    }
}
