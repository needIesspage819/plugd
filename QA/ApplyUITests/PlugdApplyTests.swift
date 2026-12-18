import XCTest

final class PlugdApplyTests: XCTestCase {
    @MainActor
    func testApplyEntryCloseAndSkipWithoutOpeningSafari() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        app.launchArguments = ["-snapshot", "apply-all", "-snapTheme", "tokyoNeon"]
        app.launch()

        func screenshot(_ name: String) {
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }
        func require(_ condition: Bool, _ reason: String, file: StaticString = #filePath, line: UInt = #line) {
            if !condition {
                screenshot("Failure")
                let tree = "Plugd state: \(app.state.rawValue), Safari state: \(safari.state.rawValue)\n\(app.debugDescription)"
                print(tree)
                let details = XCTAttachment(string: tree)
                details.name = "Failure accessibility tree"
                details.lifetime = .keepAlways
                add(details)
            }
            XCTAssertTrue(condition, reason, file: file, line: line)
        }
        func bringIntoView(_ element: XCUIElement) {
            for _ in 0..<3 where !element.isHittable { app.swipeUp() }
            for _ in 0..<3 where !element.isHittable { app.swipeDown() }
        }
        func skipFirstVisibleRow() {
            let skip = app.buttons.matching(NSPredicate(format: "label == %@", "Skip")).firstMatch
            bringIntoView(skip)
            require(skip.isHittable, "The current manual step needs a reachable Skip control.")
            skip.tap()
        }

        let startSetup = app.buttons["Start setup"]
        require(startSetup.waitForExistence(timeout: 30), "Theme Detail must expose its Apply setup sheet.")
        require(app.staticTexts["Put City Neon on your phone"].exists, "The sheet must identify the selected theme.")
        screenshot("01 Apply setup from Theme Detail")

        let close = app.navigationBars.buttons["Close"].firstMatch
        require(close.waitForExistence(timeout: 10) && close.isHittable, "Apply toolbar Close must be reachable before making changes.")
        close.tap()
        let apply = app.buttons["Put on my phone"]
        require(apply.waitForExistence(timeout: 12), "Closing setup returns to Theme Detail.")
        apply.tap()
        require(startSetup.waitForExistence(timeout: 12), "The theme's button reopens setup.")
        startSetup.tap()

        // The isolated runner normally pre-denies add-only access. Handle a fresh permission
        // prompt by declining it; never grant access or inspect any Photos content.
        let denied = NSPredicate(format: "label IN %@", ["Don’t Allow", "Don't Allow"])
        let photosHelp = app.buttons["Open Settings"]
        if !photosHelp.waitForExistence(timeout: 5) {
            let localDeny = app.alerts.buttons.matching(denied).firstMatch
            let systemDeny = springboard.alerts.buttons.matching(denied).firstMatch
            if localDeny.exists { localDeny.tap() }
            else if systemDeny.waitForExistence(timeout: 8) { systemDeny.tap() }
        }
        require(photosHelp.waitForExistence(timeout: 15), "Denied Photos access must lead to Open Settings, not Safari or a stuck spinner.")
        require(app.state == .runningForeground && safari.state != .runningForeground, "Plugd must keep focus without opening Safari.")
        screenshot("02 Photos denied without browser handoff")

        skipFirstVisibleRow()
        let manualWallpaper = app.buttons["My wallpaper is on"]
        require(manualWallpaper.waitForExistence(timeout: 12), "Skipping Photos must lead to the optional wallpaper step in simulator.")
        skipFirstVisibleRow()
        let widgetGuide = app.buttons["Show me how to add widgets"]
        require(widgetGuide.waitForExistence(timeout: 12), "Skipping wallpaper must leave widgets available as the next step.")
        require(app.staticTexts["Skipped. Your old wallpaper stays."].exists, "Skipped wallpaper must report the old wallpaper stays.")
        require(app.state == .runningForeground && safari.state != .runningForeground, "Manually skipping steps must not launch Safari.")
        screenshot("03 Wallpaper skipped, widgets next")

        skipFirstVisibleRow()
        let done = app.buttons["Done"]
        require(done.waitForExistence(timeout: 12), "Skipping optional widgets must let the user finish.")
        screenshot("04 Finish optional steps")
        done.tap()
        require(apply.waitForExistence(timeout: 12), "Done must return to the same Theme Detail.")
    }
}
