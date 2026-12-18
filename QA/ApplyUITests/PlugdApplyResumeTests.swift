import XCTest

final class PlugdApplyResumeTests: XCTestCase {
    @MainActor
    func testApplyKeepsOptOutsAcrossResumeAndReportsSkippedSteps() {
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
        let apply = app.buttons["Put on my phone"]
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

        close.tap()
        let resume = app.buttons["Finish putting it on"]
        require(resume.waitForExistence(timeout: 14) && resume.isHittable, "Theme Detail must surface the unfinished setup.")
        resume.tap()
        let resumed = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Picking up where you left off.")).firstMatch
        require(resumed.waitForExistence(timeout: 14), "The setup must reopen as a resume instead of a new setup.")
        let retry = app.buttons["Try again"].firstMatch
        bringIntoView(retry)
        require(retry.isHittable, "Denied Photos must expose its retry control after resume.")
        retry.tap()
        require(photosHelp.waitForExistence(timeout: 15), "Retry must still honor the denied Photos permission.")
        require(app.state == .runningForeground && safari.state != .runningForeground, "Resuming and retrying must not open Safari.")
        screenshot("04 Resume and retry with Photos still denied")

        skipFirstVisibleRow()
        let manualWallpaper = app.buttons["My wallpaper is on"]
        require(manualWallpaper.waitForExistence(timeout: 12), "Skipping Photos must lead to the optional wallpaper step in simulator.")
        skipFirstVisibleRow()
        let widgetGuide = app.buttons["Show me how to add widgets"]
        require(widgetGuide.waitForExistence(timeout: 12), "Skipping wallpaper must leave widgets available as the next step.")
        require(app.staticTexts["Skipped. Your old wallpaper stays."].exists, "Skipped wallpaper must report the old wallpaper stays.")
        require(app.state == .runningForeground && safari.state != .runningForeground, "Manually skipping steps must not launch Safari.")
        screenshot("05 Wallpaper skipped, widgets next")

        skipFirstVisibleRow()
        let done = app.buttons["Done"]
        require(done.waitForExistence(timeout: 12), "Skipping optional widgets must let the user finish.")
        let completion = app.staticTexts["Setup finished with skipped steps"]
        for _ in 0..<2 { dragTheSheet(towardBottom: false) }
        require(completion.exists && completion.frame.minY < app.frame.midY, "Completion must say there were skipped steps.")
        require(!app.staticTexts["City Neon is on your phone"].exists, "Completion must not claim the theme was wholly installed.")
        screenshot("06 Completion with honest skipped-step copy")
        done.tap()
        require(apply.waitForExistence(timeout: 12), "Done must return to the same Theme Detail.")
    }
}
