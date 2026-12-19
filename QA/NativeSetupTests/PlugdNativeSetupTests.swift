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

    // This drives the new feature screens, not the separate Apple installer or editor.
    @MainActor
    func testSetupCheckpointAndOptInAppShortcutArtwork() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-plugd.autoCharge", "NO", "-plugd.liveActivity", "NO",
                               "-plugd.notifyFull", "NO", "-plugd.notify80", "NO"]
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        let shortcuts = XCUIApplication(bundleIdentifier: "com.apple.shortcuts")
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        func named(_ id: String) -> XCUIElement {
            app.descendants(matching: .any).matching(identifier: id).firstMatch
        }
        func reveal(_ item: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
            if item.waitForExistence(timeout: 5) && item.isHittable { return }
            for _ in 0..<6 where !item.isHittable { app.swipeUp() }
            XCTAssertTrue(item.isHittable, "Expected a visible control: \(item.identifier)", file: file, line: line)
        }
        func touch(_ item: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
            reveal(item, file: file, line: line)
            item.tap()
        }
        func noHandoff(_ context: String, file: StaticString = #filePath, line: UInt = #line) {
            XCTAssertEqual(app.state, .runningForeground, context, file: file, line: line)
            for external in [safari, shortcuts, settings] {
                XCTAssertNotEqual(external.state, .runningForeground, context, file: file, line: line)
            }
        }
        func shot(_ name: String) {
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            a.name = name
            a.lifetime = .keepAlways
            add(a)
        }
        func xDismiss(_ title: String) {
            touch(app.navigationBars[title].buttons["Done"].firstMatch)
        }
        func tab(_ title: String) {
            let button = app.tabBars.buttons[title].firstMatch
            if !button.isHittable { app.swipeDown() }
            touch(button)
        }
        func openCheckpoint() {
            tab("Home")
            touch(app.buttons["Settings"].firstMatch)
            touch(app.buttons["plugd.settings.checkpoint"].firstMatch)
            XCTAssertTrue(app.navigationBars["Setup checkpoint"].waitForExistence(timeout: 20))
        }
        func closeCheckpoint() {
            xDismiss("Setup checkpoint")
            touch(app.buttons["Done"].firstMatch) // parent Settings close button
        }
        func homeTheme(_ name: String) {
            tab("Home")
            touch(app.buttons["plugd.home.setup"].firstMatch)
            let themeStatus = named("plugd.setup.themeStatus")
            XCTAssertTrue(themeStatus.waitForExistence(timeout: 15))
            XCTAssertEqual(themeStatus.label, name)
            touch(app.buttons["plugd.setup.done"].firstMatch)
        }
        func switchTheme(_ name: String) {
            tab("Themes")
            let search = app.textFields["Search names, moods, colours"].firstMatch
            touch(search)
            let clear = app.buttons["Clear theme search"].firstMatch
            if clear.exists { touch(clear); touch(search) }
            search.typeText(name)
            touch(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ".")).firstMatch)
            touch(app.buttons["plugd.theme.apply"].firstMatch)
            let status = named("plugd.setup.themeStatus")
            XCTAssertTrue(status.waitForExistence(timeout: 15))
            XCTAssertEqual(status.label, name)
            touch(app.buttons["plugd.setup.done"].firstMatch)
            touch(app.buttons["Close"].firstMatch)
        }

        app.launch()
        let welcome = app.buttons["plugd.welcome.apply"].firstMatch
        if welcome.waitForExistence(timeout: 3) { welcome.tap() }
        switchTheme("Black Iris")
        homeTheme("Black Iris")
        openCheckpoint()
        let save = app.buttons["plugd.checkpoint.save"].firstMatch
        XCTAssertTrue(save.label.contains("Save checkpoint"), "Use a clean simulator without a previous checkpoint")
        touch(save)
        let status = named("plugd.checkpoint.status")
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(status.label, "Saved on this install.")
        shot("05 Black Iris checkpoint stored")
        closeCheckpoint()

        switchTheme("City Neon")
        homeTheme("City Neon")
        openCheckpoint()
        let restore = app.buttons["plugd.checkpoint.restore"].firstMatch
        touch(restore)
        touch(app.buttons["Cancel"].firstMatch)
        closeCheckpoint()
        homeTheme("City Neon")
        noHandoff("Cancel must not change the current theme or open another app")

        openCheckpoint()
        touch(restore)
        touch(app.buttons["Restore"].firstMatch)
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(status.label, "Settings restored.")
        shot("06 Restored checkpoint after explicit confirmation")
        closeCheckpoint()
        app.terminate()
        app.launch()
        homeTheme("Black Iris")

        tab("Icons")
        let artwork = app.buttons["plugd.icons.appShortcut"].firstMatch
        reveal(artwork)
        XCTAssertFalse(artwork.isEnabled, "Fresh default with no app selected must not start creating a shortcut")
        let search = app.textFields.firstMatch
        touch(search)
        search.typeText("Calculator")
        touch(app.buttons["plugd.icons.catalog.calculator"].firstMatch)
        touch(artwork)
        let guide = named("plugd.shortcuts.guide")
        XCTAssertTrue(guide.waitForExistence(timeout: 15), "Opt-in artwork guide appears inside Plugd")
        reveal(app.buttons["plugd.shortcuts.saveAndOpen"].firstMatch)
        XCTAssertTrue(app.buttons["plugd.shortcuts.saveAndOpen"].firstMatch.isEnabled, "One explicit app can be exported")
        XCTAssertFalse(app.buttons["plugd.icons.advancedWebClips"].firstMatch.isHittable)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Download profile")).firstMatch.isHittable)
        noHandoff("Artwork preview itself must not open Shortcuts or Safari")
        shot("07 Intentional Calculator artwork, not a profile")
    }
}
