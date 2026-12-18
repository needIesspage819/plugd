import XCTest

// Real first launch with the user's app navigation. No -snapshot or onboarded override.
final class PlugdProActualEntryTests: XCTestCase {
    @MainActor
    func testFreshOnboardingHomeChargeAndThemePicker() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = [
            "-plugd.autoCharge", "NO", "-plugd.liveActivity", "NO",
            "-plugd.notifyFull", "NO", "-plugd.notify80", "NO"
        ]
        app.launch()
        XCTAssertEqual(app.frame.size, CGSize(width: 402, height: 874), "Expected the iPhone 18 Pro viewport.")

        for message in ["Make it yours", "Icons for 1,000 apps and real art themes", "Charging, upgraded"] {
            XCTAssertTrue(app.staticTexts[message].waitForExistence(timeout: 35), "First-launch page: \(message)")
            app.buttons["Next"].firstMatch.tap()
        }
        XCTAssertTrue(app.staticTexts["Pick a start"].waitForExistence(timeout: 25))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Start with ")).firstMatch.tap()
        let putOnPhone = app.buttons["Put on my phone"].firstMatch
        XCTAssertTrue(putOnPhone.waitForExistence(timeout: 45), "Onboarding must reach the real Plugd Home.")
        XCTAssertFalse(app.buttons["home-signing-help"].exists, "Unsigned simulator must not show signing expiration.")
        screenshot("01 Fresh onboarding reaches Plugd Home")

        let charge = app.tabBars.buttons["Charge"].firstMatch
        XCTAssertTrue(charge.waitForExistence(timeout: 25))
        charge.tap()
        let open = app.buttons["Show charging screen"].firstMatch
        reveal(open, in: app)
        open.tap()
        let close = app.buttons["charging-close"].firstMatch
        // Don't depend on the first 3 seconds of system/accessibility chrome.
        Thread.sleep(forTimeInterval: 5.5)
        XCTAssertFalse(open.isHittable, "Full-screen charge must cover the Charge tab.")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(close.waitForExistence(timeout: 20) && close.isHittable)
        screenshot("02 Actual Charge screen with Close")
        close.tap()
        XCTAssertTrue(open.waitForExistence(timeout: 20) && open.isHittable)

        let themes = app.tabBars.buttons["Themes"].firstMatch
        XCTAssertTrue(themes.waitForExistence(timeout: 25))
        themes.tap()
        let search = app.textFields["Search names, moods, colours"].firstMatch
        reveal(search, in: app)
        search.tap()
        search.typeText("Black Iris")
        let blackIris = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Black Iris.")).firstMatch
        reveal(blackIris, in: app)
        blackIris.tap()

        let segments = app.segmentedControls.firstMatch
        let home = segments.buttons["Home Screen"]
        let lock = segments.buttons["Lock Screen"]
        XCTAssertTrue(home.waitForExistence(timeout: 25) && home.isHittable)
        expectSelected(home)
        screenshot("03 Black Iris actual Theme Detail Home preview")
        lock.tap()
        expectSelected(lock)
        screenshot("04 Black Iris actual Theme Detail Lock preview")
        home.tap()
        expectSelected(home)
        XCTAssertTrue(app.buttons["Put on my phone"].firstMatch.isHittable, "Detail primary action should be reachable.")
    }

    @MainActor
    private func expectSelected(_ item: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let selected = NSPredicate { _, _ in item.exists && item.isSelected }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: selected, object: nil)], timeout: 20),
                       .completed, file: file, line: line)
    }

    @MainActor
    private func reveal(_ item: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        _ = item.waitForExistence(timeout: 25)
        for _ in 0..<5 where !item.isHittable {
            let y1 = app.coordinate(withNormalizedOffset: CGVector(dx: 0.13, dy: 0.49))
            let y2 = app.coordinate(withNormalizedOffset: CGVector(dx: 0.13, dy: 0.23))
            y1.press(forDuration: 0.08, thenDragTo: y2)
        }
        XCTAssertTrue(item.isHittable, "Expected control must be reachable.", file: file, line: line)
    }

    @MainActor
    private func screenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
