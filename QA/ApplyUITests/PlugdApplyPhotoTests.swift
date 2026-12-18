import XCTest

final class PlugdApplyPhotoTests: XCTestCase {
    @MainActor
    func testDenied() {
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
        func dragTheSheet(towardBottom: Bool) {
            let upper = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.35))
            let lower = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.73))
            let start = towardBottom ? lower : upper
            let end = towardBottom ? upper : lower
            start.press(forDuration: 0.08, thenDragTo: end)
        }
        func turnOff(_ label: String) {
            let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
            let safeBottom = app.frame.maxY - 125
            for _ in 0..<3 where !toggle.isHittable || toggle.frame.maxY > safeBottom {
                dragTheSheet(towardBottom: true)
            }
            require(toggle.isHittable && toggle.frame.maxY <= safeBottom, "The setup option \(label) must be above the sticky button.")
            require((toggle.value as? String) == "1", "The fresh fixture must initially enable \(label).")
            func tapVisibleSwitch(inset: CGFloat) {
                let bounds = toggle.frame
                let point = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
                    .withOffset(CGVector(dx: bounds.maxX - inset, dy: bounds.midY))
                point.tap()
            }
            func becameOff() -> Bool {
                let off = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "0"), object: toggle)
                return XCTWaiter.wait(for: [off], timeout: 9) == .completed
            }
            tapVisibleSwitch(inset: 24)
            var off = becameOff()
            if !off && (toggle.value as? String) == "1" {
                tapVisibleSwitch(inset: 43)
                off = becameOff()
            }
            require(off, "The user's explicit opt-out must be visible.")
        }
        let startSetup = app.buttons["Start setup"]
        require(startSetup.waitForExistence(timeout: 30), "Theme Detail must expose its Apply setup sheet.")
        require(app.staticTexts["Put City Neon on your phone"].exists, "The sheet must identify the selected theme.")
        screenshot("01 Apply setup from Theme Detail")

        let options = NSPredicate(format: "label BEGINSWITH %@", "Setup options")
        let groupButton = app.buttons.matching(options).firstMatch
        let groupText = app.staticTexts.matching(options).firstMatch
        let setupOptions = groupButton.exists ? groupButton : groupText
        require(setupOptions.isHittable, "The optional setup control must be visible before the checklist.")
        setupOptions.tap()
        turnOff("Also save a live Lock Screen")
        screenshot("02 Live Photo opted out before setup")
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
        screenshot("03 Photos denied without browser handoff")

    }

    @MainActor
    func testGrantedAfterDenial() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "apply-all", "-snapTheme", "tokyoNeon"]
        app.launch()
        let resume = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Picking up where you left off.")).firstMatch
        XCTAssertTrue(resume.waitForExistence(timeout: 25))
        let retry = app.buttons["Try again"].firstMatch
        let origin = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.69))
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.35))
        for _ in 0..<3 where !retry.isHittable { origin.press(forDuration: 0.08, thenDragTo: top) }
        XCTAssertTrue(retry.isHittable)
        retry.tap()
        XCTAssertTrue(app.buttons["My wallpaper is on"].waitForExistence(timeout: 30))
        let saved = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Saved the wallpaper")).firstMatch
        XCTAssertTrue(saved.exists)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Granted add-only: saved wallpaper and advanced to manual step"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
