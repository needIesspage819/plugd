import XCTest

final class PlugdThemePreviewTests: XCTestCase {
    @MainActor
    func testAccessibleHomePrimaryAction() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "home", "-snapTheme", "kilnCourt"]
        app.launch()

        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 45), "The real Home screen must appear.")
        capture("Accessibility large - Kiln Court Home")
        XCTAssertTrue(settings.isHittable, "Settings must stay reachable.")
        let apply = app.buttons["Put on my phone"]
        XCTAssertTrue(apply.isHittable && app.frame.contains(apply.frame),
                      "Home’s Apply button must be fully visible without scrolling.")
        apply.tap()
        XCTAssertTrue(app.staticTexts["Put Kiln Court on your phone"].waitForExistence(timeout: 20),
                      "Home’s primary button must open the setup sheet.")
        capture("Accessibility large - Home Apply entry")
    }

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
        apply.tap()
        XCTAssertTrue(app.staticTexts["Put Kiln Court on your phone"].waitForExistence(timeout: 20),
                      "Theme detail’s primary button must open the setup sheet.")
        capture("Accessibility large - Detail Apply entry")
    }

    @MainActor
    private func assertSelected(_ button: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(button.wait(for: \.isSelected, toEqual: true, timeout: 10),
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
