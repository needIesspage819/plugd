import XCTest

// Covers the two actual buttons, not the bypassing "-snapshot charging" route.
// The shell runner sets Dynamic Type before each group and reuses one app build.
final class PlugdAccessibilityTests: XCTestCase {
    @MainActor
    private func snapshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    private func require(_ condition: Bool, _ reason: String, app: XCUIApplication,
                         file: StaticString = #filePath, line: UInt = #line) {
        if !condition {
            snapshot("Failure")
            let tree = XCTAttachment(string: app.debugDescription)
            tree.name = "Failure accessibility hierarchy"
            tree.lifetime = .keepAlways
            add(tree)
        }
        XCTAssertTrue(condition, reason, file: file, line: line)
    }

    @MainActor
    private func launch(_ app: XCUIApplication, snapshot: String?) {
        continueAfterFailure = false
        // Argument-domain overrides only on this disposable sim. No notes, photos, notification
        // prompts, profiles, Wi-Fi setup, real account or PC interaction.
        app.launchArguments = [
            "-plugd.onboarded", "YES", "-plugd.theme", "tokyoNeon",
            "-plugd.autoCharge", "NO", "-plugd.liveCharging", "NO",
            "-plugd.liveActivity", "NO", "-plugd.notifyFull", "NO", "-plugd.notify80", "NO"
        ]
        if let snapshot {
            app.launchArguments += ["-snapshot", snapshot, "-snapTheme", "tokyoNeon"]
        }
        app.launch()
        let frame = app.frame
        require(frame.width == 375 && frame.height == 812,
                "Expected the actual 375 × 812 iPhone 12 mini viewport; got \(frame).", app: app)
    }

    @MainActor
    private func waitUntilNotHittable(_ target: XCUIElement, timeout: TimeInterval) -> Bool {
        let condition = NSPredicate { _, _ in !target.isHittable }
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: condition, object: nil)],
                              timeout: timeout) == .completed
    }

    @MainActor
    private func swipeUp(_ app: XCUIApplication) {
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.44, dy: 0.38))
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.44, dy: 0.72))
        bottom.press(forDuration: 0.08, thenDragTo: top)
    }

    @MainActor
    private func requireNoHandoff(_ app: XCUIApplication) {
        require(app.state == .runningForeground
                && XCUIApplication(bundleIdentifier: "com.apple.mobilesafari").state != .runningForeground
                && XCUIApplication(bundleIdentifier: "com.apple.Preferences").state != .runningForeground,
                "Help must stay in Plugd, without Safari or Settings.", app: app)
    }

    @MainActor
    func testAccessibilitySizeKeepsChargingCloseHittable() {
        let app = XCUIApplication()
        launch(app, snapshot: "charge")
        let open = app.buttons["Show charging screen"].firstMatch
        require(open.waitForExistence(timeout: 35) && open.isHittable, "Charge must show its real preview button.", app: app)
        open.tap()

        let close = app.buttons["charging-close"].firstMatch
        require(close.waitForExistence(timeout: 18), "Full-screen preview must expose its explicit Close.", app: app)
        Thread.sleep(forTimeInterval: 5.5) // longer than the regular 3s chrome timeout
        require(close.exists && close.isHittable && close.label == "Close",
                "At accessibility-large, the labeled Close must still be hittable after the timeout.", app: app)
        require(close.frame.width >= 44 && close.frame.height >= 44,
                "The Close hit target must remain at least 44 points.", app: app)
        snapshot("01 12 mini accessibility-size charging Close after timeout")
        close.tap()
        require(open.waitForExistence(timeout: 15) && open.isHittable,
                "Close must dismiss the full-screen charging preview.", app: app)
    }

    @MainActor
    func testStandardSizeHidesChargingCloseAndTapRevealsIt() {
        let app = XCUIApplication()
        launch(app, snapshot: "charge")
        let open = app.buttons["Show charging screen"].firstMatch
        let close = app.buttons["charging-close"].firstMatch
        require(open.waitForExistence(timeout: 35) && open.isHittable, "Charge must show its real preview button.", app: app)
        open.tap()
        require(waitUntilNotHittable(open, timeout: 12), "The preview must cover the Charge tab.", app: app)

        // No assertion on the 3-second transient first frame: on a slow runner the AX query
        // itself can outlive it. Prove the post-timeout absence and actual tap-to-reveal instead.
        Thread.sleep(forTimeInterval: 5.5)
        require(waitUntilNotHittable(close, timeout: 10) && !close.exists,
                "At normal Dynamic Type, fresh preview chrome must still hide.", app: app)
        snapshot("02 12 mini standard charging chrome hidden")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        require(close.waitForExistence(timeout: 14) && close.isHittable,
                "Tapping the preview should reveal the labeled Close.", app: app)
        snapshot("03 12 mini standard charging Close revealed")
        close.tap()
        require(open.waitForExistence(timeout: 15) && open.isHittable,
                "The restored Close should dismiss.", app: app)
    }

    @MainActor
    func testSigningHelpShowsFixtureDateAndWindowsStepsAtAccessibilitySize() {
        let app = XCUIApplication()
        launch(app, snapshot: "home")
        let help = app.buttons["home-signing-help"].firstMatch
        require(help.waitForExistence(timeout: 45) && help.isHittable,
                "The fixture signing row must expose a hittable accessibility-identified button.", app: app)
        help.tap()

        let nav = app.navigationBars["App signing"].firstMatch
        let date = app.staticTexts["signing-expiry-date"].firstMatch
        require(nav.waitForExistence(timeout: 20) && date.waitForExistence(timeout: 12) && date.isHittable,
                "The help sheet must expose the formatted fixture date near the top.", app: app)
        require(date.label.contains(where: { $0.isNumber }),
                "The date row must expose a formatted date, not an empty placeholder.", app: app)
        snapshot("04 12 mini app signing with synthetic date")

        let sameAccount = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "same Apple Account and bundle ID")).firstMatch
        let noDelete = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "delete Plugd")).firstMatch
        for _ in 0..<5 where !sameAccount.isHittable { swipeUp(app) }
        require(sameAccount.isHittable, "At accessibility size, the same-account and bundle-ID instruction must be scrollable.", app: app)
        snapshot("05 12 mini renewal instructions at accessibility size")
        for _ in 0..<4 where !noDelete.isHittable { swipeUp(app) }
        require(noDelete.isHittable, "The warning not to delete Plugd must remain reachable.", app: app)
        requireNoHandoff(app)

        let done = nav.buttons["Done"].firstMatch
        require(done.isHittable, "Done must remain reachable while the instructions scroll.", app: app)
        done.tap()
        require(help.waitForExistence(timeout: 15) && help.isHittable, "Done must return to the Home countdown.", app: app)
        requireNoHandoff(app)
    }

    @MainActor
    func testUnsignedSimulatorHomeDoesNotInventSigningCountdown() {
        let app = XCUIApplication()
        launch(app, snapshot: nil) // The runner verifies the built app has no embedded profile.
        let apply = app.buttons["Put on my phone"].firstMatch
        require(apply.waitForExistence(timeout: 45) && apply.isHittable,
                "The real unsnapshotted Home must load before checking the negative case.", app: app)
        require(!app.buttons["home-signing-help"].exists,
                "Unsigned simulator Home must not show a synthetic signing countdown.", app: app)
        requireNoHandoff(app)
        snapshot("06 12 mini unsigned Home with no countdown")
    }
}
