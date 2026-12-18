import XCTest

final class PlugdNavigationTests: XCTestCase {
    @MainActor
    func testAccessibleTabsStayAvailableAfterScrolling() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "home", "-snapTheme", "tokyoNeon"]
        app.launch()

        let bar = app.tabBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 20), "The real Home tab bar must be visible.")
        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        XCTAssertTrue(settings.isHittable)
        let initialHeroY = settings.frame.midY

        // Drag the page rather than a button or the horizontal poster carousel.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.66))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.25))
        start.press(forDuration: 0.1, thenDragTo: end)
        XCTAssertTrue(!settings.exists || !settings.isHittable || settings.frame.midY < initialHeroY - 50,
                      "The page must actually move before checking for a minimized bar.")

        for name in ["Home", "Themes", "Icons", "Walls", "Charge"] {
            XCTAssertTrue(bar.buttons[name].isHittable, "\(name) should be reachable without expanding the bar.")
        }
        let charge = bar.buttons["Charge"]
        charge.tap()
        XCTAssertTrue(charge.isSelected, "One tap must select Charge.")
    }
}

final class PlugdMixerTests: XCTestCase {
    @MainActor
    func testChargingChoicesUpdateThePreview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "theme-mixer", "-snapTheme", "tokyoNeon"]
        app.launch()
        let tab = app.segmentedControls.buttons["Charging"]
        XCTAssertTrue(tab.waitForExistence(timeout: 25))
        tab.tap()
        for name in ["Pulse Orb", "Rings"] {
            let button = app.buttons[name].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 10))
            if !button.isHittable { app.swipeUp() }
            button.tap()
            let preview = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Charging preview: " + name)).firstMatch
            XCTAssertTrue(preview.waitForExistence(timeout: 10))
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Theme Mixer Charging preview"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
