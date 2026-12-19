import XCTest

// Real foreground launch: no -snapshot, no injected theme, and no "onboarded" override.
// Use a fresh simulator. This verifies the app's default actions; it cannot certify
// Safari/prompt behavior after deliberately installing a profile on a physical device.
final class PlugdNativeSetupTests: XCTestCase {
    @MainActor
    func testNativeThemeFromHomeAndDetailSurvivesRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-plugd.autoCharge", "NO", "-plugd.liveActivity", "NO",
                               "-plugd.notifyFull", "NO", "-plugd.notify80", "NO"]
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        let shortcuts = XCUIApplication(bundleIdentifier: "com.apple.shortcuts")
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func element(_ id: String) -> XCUIElement {
            app.descendants(matching: .any).matching(identifier: id).firstMatch
        }
        func assertNoHandoff(_ step: String, file: StaticString = #filePath, line: UInt = #line) {
            XCTAssertEqual(app.state, .runningForeground, "Lost Plugd at " + step, file: file, line: line)
            for external in [safari, shortcuts, settings] {
                XCTAssertNotEqual(external.state, .runningForeground, "System handoff at " + step, file: file, line: line)
            }
            XCTAssertFalse(springboard.alerts.firstMatch.exists, "System permission alert at " + step, file: file, line: line)
            XCTAssertFalse(app.alerts.firstMatch.exists, "Unexpected confirmation at " + step, file: file, line: line)
            for label in ["Open icon installer", "Open installer again", "I installed the icons"] {
                XCTAssertFalse(app.buttons[label].firstMatch.isHittable, "Profile action exposed on default path at " + step,
                               file: file, line: line)
            }
        }
        func reveal(_ item: XCUIElement) {
            if item.waitForExistence(timeout: 5) && item.isHittable { return }
            for _ in 0..<4 where !item.isHittable { app.swipeUp() }
            XCTAssertTrue(item.isHittable)
        }
        func shot(_ name: String) {
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func enterSetup(from id: String, label: String) {
            let button = app.buttons[id].firstMatch
            reveal(button)
            button.tap()
            XCTAssertTrue(element("plugd.setup.themeStatus").waitForExistence(timeout: 20), label)
            XCTAssertTrue(element("plugd.setup.widgets").exists, "Widgets should be optional")
            XCTAssertTrue(element("plugd.setup.wallpaper").exists, "Wallpaper should be optional")
            XCTAssertFalse(element("plugd.setup.advanced").isHittable, "Bulk extras must start closed")
            assertNoHandoff(label)
            shot(label)
        }
        func finish() {
            let done = app.buttons["plugd.setup.done"].firstMatch
            reveal(done)
            done.tap()
            XCTAssertTrue(element("plugd.setup.themeStatus").waitForNonExistence(timeout: 10))
            assertNoHandoff("Done")
        }
        func blackIrisCard() -> XCUIElement {
            app.tabBars.buttons["Themes"].firstMatch.tap()
            let search = app.textFields["Search names, moods, colours"].firstMatch
            reveal(search)
            search.tap()
            search.typeText("Black Iris")
            let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Black Iris.")).firstMatch
            reveal(card)
            return card
        }
        app.launch()
        XCTAssertTrue(app.staticTexts["Choose a theme"].waitForExistence(timeout: 35), "A clean simulator must start at the one-screen picker")
        let start = app.buttons["plugd.welcome.apply"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10) && start.isHittable)
        XCTAssertFalse(app.buttons["Next"].firstMatch.isHittable, "No tutorial carousel before theme choice")
        start.tap()

        enterSetup(from: "plugd.home.setup", label: "01 Native setup from first-launch Home")
        // Expanding the menu itself must not install anything or switch apps.
        let extras = element("plugd.setup.extras")
        reveal(extras)
        extras.tap()
        let advanced = element("plugd.setup.advanced")
        reveal(advanced)
        assertNoHandoff("Opening the extras disclosure")
        shot("02 Optional extras require another explicit action")
        finish()

        let blackIris = blackIrisCard()
        XCTAssertFalse(blackIris.label.contains(". In use"), "Select a different theme for the persistence test")
        blackIris.tap()
        enterSetup(from: "plugd.theme.apply", label: "03 Apply a different theme from Detail")
        XCTAssertEqual(element("plugd.setup.themeStatus").label, "Black Iris")
        finish()

        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["plugd.home.setup"].firstMatch.waitForExistence(timeout: 35), "Relaunch must skip onboarding")
        let activeCard = blackIrisCard()
        XCTAssertTrue(activeCard.label.contains(". In use"), "The chosen native theme did not survive relaunch")
        assertNoHandoff("Persisted theme")
        shot("04 Black Iris in use after relaunch")
    }
}
