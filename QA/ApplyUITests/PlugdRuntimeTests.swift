import XCTest

final class PlugdRuntimeTests: XCTestCase {
    @MainActor
    private func shot(_ name: String) {
        let item = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        item.name = name
        item.lifetime = .keepAlways
        add(item)
    }

    @MainActor
    private func check(_ condition: Bool, _ reason: String, app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        if !condition {
            shot("Failure")
            let details = XCTAttachment(string: app.debugDescription)
            details.name = "Failure accessibility hierarchy"
            details.lifetime = .keepAlways
            add(details)
        }
        XCTAssertTrue(condition, reason, file: file, line: line)
    }

    @MainActor
    private func scroll(_ app: XCUIApplication, down: Bool = true) {
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.44, dy: 0.38))
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.44, dy: 0.72))
        (down ? bottom : top).press(forDuration: 0.08, thenDragTo: down ? top : bottom)
    }

    @MainActor
    private func reveal(_ element: XCUIElement, app: XCUIApplication) {
        for _ in 0..<3 where !element.isHittable { scroll(app) }
        for _ in 0..<3 where !element.isHittable { scroll(app, down: false) }
    }

    @MainActor
    func testApplyRemainsLocalAfterPhotosDeniedAndOptionalStepsSkipped() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        app.launchArguments = ["-snapshot", "apply-all", "-snapTheme", "tokyoNeon"]
        app.launch()

        let start = app.buttons["Start setup"]
        check(start.waitForExistence(timeout: 35) && start.isHittable, "Theme Detail must show a usable Apply entry.", app: app)
        let setupOptions = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Setup options")).firstMatch
        check(setupOptions.isHittable, "Optional setup choices must be visible without opening them.", app: app)
        start.tap()
        let deniedCopy = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Plugd can't add to Photos.")).firstMatch
        check(deniedCopy.waitForExistence(timeout: 55), "Denied Photos must expose the in-app permission explanation.", app: app)
        let settings = app.buttons["Open Settings"]
        check(settings.waitForExistence(timeout: 25) && settings.isHittable, "The visible permission screen must offer Open Settings without starting it.", app: app)
        check(app.state == .runningForeground && safari.state != .runningForeground, "Apply must stay in Plugd.", app: app)
        shot("01 Apply with disposable simulator Photos denied")
        func skipNext() {
            let skip = app.buttons.matching(NSPredicate(format: "label == %@", "Skip")).firstMatch
            let safeBottom = app.frame.maxY - 110
            for _ in 0..<3 where !skip.isHittable || skip.frame.maxY > safeBottom { scroll(app) }
            check(skip.isHittable && skip.frame.maxY <= safeBottom, "The current Skip control must be above the sticky action.", app: app)
            skip.tap()
        }
        skipNext()
        check(app.buttons["My wallpaper is on"].waitForExistence(timeout: 12), "After skipping Photos, wallpaper should remain a manual step.", app: app)
        skipNext()
        check(app.staticTexts["Skipped. Your old wallpaper stays."].exists, "Skipping wallpaper must not claim it changed.", app: app)
        check(app.buttons["Show me how to add widgets"].waitForExistence(timeout: 12), "Widgets must remain an optional next step.", app: app)
        skipNext()
        let done = app.buttons["Done"]
        check(done.waitForExistence(timeout: 14), "Skipping optional steps must let the user finish.", app: app)
        for _ in 0..<2 { scroll(app, down: false) }
        check(app.staticTexts["Setup finished with skipped steps"].exists, "Completion must identify the skipped steps.", app: app)
        check(app.state == .runningForeground && safari.state != .runningForeground, "No automatic browser handoff should occur.", app: app)
        shot("02 Skipped installation steps reported accurately")
        done.tap()
        check(app.buttons["Put on my phone"].waitForExistence(timeout: 14), "Done should return to Theme Detail.", app: app)
    }

    @MainActor
    func testGalleryMixerSaveAndUnseededRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch() // Fresh install, no Snapshot arguments, real onboarding.
        let onboardingSkip = app.buttons["Skip"].firstMatch
        check(onboardingSkip.waitForExistence(timeout: 35), "A fresh install should show the onboarding entry.", app: app)
        onboardingSkip.tap()
        let begin = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Start with ")).firstMatch
        check(begin.waitForExistence(timeout: 20), "Onboarding should offer a starting theme.", app: app)
        begin.tap()
        let tabs = app.tabBars.firstMatch
        let themes = tabs.buttons["Themes"]
        check(themes.waitForExistence(timeout: 30), "The app should reach Home and expose Themes.", app: app)
        themes.tap()
        let mix = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Mix themes")).firstMatch
        reveal(mix, app: app)
        check(mix.isHittable, "Themes must expose its real Mix themes card.", app: app)
        mix.tap()
        let save = app.buttons["Save + use"]
        check(save.waitForExistence(timeout: 20), "The Mixer sheet should open without terminating Plugd.", app: app)

        func section(_ title: String) {
            let segment = app.segmentedControls.buttons[title].firstMatch
            check(segment.isHittable, "Mixer must expose the \(title) tab.", app: app)
            segment.tap()
        }
        func pick(_ label: String) {
            let tile = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
            for _ in 0..<4 where !tile.isHittable {
                let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.79, dy: 0.90))
                let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.29, dy: 0.90))
                from.press(forDuration: 0.06, thenDragTo: to)
            }
            check(tile.isHittable, "\(label) must be reachable in the mixer.", app: app)
            tile.tap()
        }
        pick("Sunset Drive")
        section("Icons")
        pick("Midnight Glass")
        section("Charging")
        pick("Pulse Orb")
        let pulse = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Charging preview: Pulse Orb")).firstMatch
        check(pulse.waitForExistence(timeout: 15), "Pulse Orb must update the preview.", app: app)
        pick("Rings")
        let rings = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Charging preview: Rings")).firstMatch
        check(rings.waitForExistence(timeout: 15), "Rings must change the preview again.", app: app)
        shot("03 Mixer charging selection on iPhone 12 mini")

        let name = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "Sunset Glass")).firstMatch
        check(name.waitForExistence(timeout: 20) && name.isHittable, "The visible Sunset Glass mixer name prompt should be editable.", app: app)
        name.tap()
        name.typeText("QA Coast Mix")
        let keyboardDone = app.keyboards.buttons["Done"].firstMatch
        if keyboardDone.exists { keyboardDone.tap() }
        save.tap()
        let home = app.tabBars.firstMatch.buttons["Home"]
        check(home.waitForExistence(timeout: 15), "Saving the mix should dismiss its sheet.", app: app)
        home.tap()
        let custom = app.staticTexts["QA Coast Mix"].firstMatch
        check(custom.waitForExistence(timeout: 20), "Home must show the newly applied mix.", app: app)
        app.terminate()
        app.launch() // No -snapshot: this must read the actual stored active theme.
        check(custom.waitForExistence(timeout: 35), "A cold relaunch must restore the custom mix.", app: app)
        shot("04 Custom theme on Home after unseeded relaunch")

        app.tabBars.firstMatch.buttons["Themes"].tap()
        let search = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "Search names, moods, colours")).firstMatch
        reveal(search, app: app)
        check(search.isHittable, "Themes search must remain usable after saving and relaunch.", app: app)
        search.tap()
        search.typeText("Signal Coast")
        let result = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Signal Coast")).firstMatch
        check(result.waitForExistence(timeout: 20), "An exact Signal Coast search must return its theme card.", app: app)
        if !result.isHittable { search.typeText("\n"); reveal(result, app: app) }
        check(result.isHittable, "The gallery result must open on a mini-sized screen.", app: app)
        result.tap()
        let lock = app.segmentedControls.buttons["Lock Screen"].firstMatch
        check(lock.waitForExistence(timeout: 20), "The result should open Theme Detail with a labeled Lock Screen preview.", app: app)
        lock.tap()
        check(lock.isSelected, "Theme Detail must actually select the Lock Screen tab.", app: app)
        let badge = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", " icons", " widgets")).firstMatch
        if badge.exists { print("Signal Coast theme detail badge: \(badge.label)") }
        shot("05 Signal Coast search result Lock Screen")
    }
}
