import XCTest

final class PlugdThemePreviewTests: XCTestCase {
    @MainActor
    func testKilnCourtPreviewSwitchesBothWays() {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Use the existing theme detail entry point; all assertions and taps below use the real sheet.
        app.launchArguments = ["-snapshot", "theme-detail", "-snapTheme", "kilnCourt"]
        app.launch()
        defer { capture("Kiln Court - final screen") }

        let lock = app.buttons["Lock Screen"]
        let home = app.buttons["Home Screen"]
        let apply = app.buttons["Put on my phone"]
        XCTAssertTrue(app.staticTexts["Kiln Court"].firstMatch.waitForExistence(timeout: 45))
        XCTAssertTrue(lock.waitForExistence(timeout: 15), "The real theme detail controls must appear.")
        XCTAssertTrue(home.isHittable && lock.isHittable, "Both preview destinations should be directly tappable.")
        XCTAssertTrue(apply.isHittable && app.frame.contains(apply.frame),
                      "Put on my phone must be fully on-screen without scrolling.")
        assertSelected(home)
        XCTAssertFalse(lock.isSelected)
        capture("Kiln Court - Home Screen")

        lock.tap()
        assertSelected(lock)
        XCTAssertFalse(home.isSelected)
        XCTAssertTrue(apply.isHittable)
        capture("Kiln Court - Lock Screen")

        home.tap()
        assertSelected(home)
        XCTAssertFalse(lock.isSelected)
        XCTAssertTrue(apply.isHittable)
        capture("Kiln Court - back to Home Screen")
    }

    @MainActor
    private func assertSelected(_ button: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let selected = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isSelected == true"),
            object: button
        )
        XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: 10), .completed,
                       "\(button.label) should become the selected preview.", file: file, line: line)
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
