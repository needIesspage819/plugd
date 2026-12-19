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

    // Keep shortcut-artwork reachability separate from checkpoint results.
    @MainActor
    func testExplicitShortcutArtworkDoesNotOpenSafari() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-plugd.autoCharge", "NO", "-plugd.liveActivity", "NO",
                               "-plugd.notifyFull", "NO", "-plugd.notify80", "NO"]
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        let shortcuts = XCUIApplication(bundleIdentifier: "com.apple.shortcuts")
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        func reveal(_ item: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
            if item.waitForExistence(timeout: 8) && item.isHittable { return }
            let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.14, dy: 0.67))
            let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.14, dy: 0.34))
            for _ in 0..<4 where !item.isHittable {
                bottom.press(forDuration: 0.08, thenDragTo: top)
            }
            XCTAssertTrue(item.isHittable, "Expected a visible artwork control", file: file, line: line)
        }
        app.launch()
        let welcome = app.buttons["plugd.welcome.apply"].firstMatch
        if welcome.waitForExistence(timeout: 3) { welcome.tap() }
        let icons = app.tabBars.buttons["Icons"].firstMatch
        XCTAssertTrue(icons.waitForExistence(timeout: 12) && icons.isHittable)
        icons.tap()

        let setup = app.buttons["plugd.icons.appShortcut"].firstMatch
        XCTAssertTrue(setup.waitForExistence(timeout: 15))
        XCTAssertFalse(setup.isEnabled, "No artwork may be set up until the user picks an app")
        // Phone is already in the first Popular row on both sizes; this isn't a search-box test.
        let phone = app.buttons["plugd.icons.catalog.phone"].firstMatch
        reveal(phone)
        phone.tap()
        reveal(setup)
        XCTAssertTrue(setup.isEnabled)
        setup.tap()
        let guide = app.descendants(matching: .any).matching(identifier: "plugd.shortcuts.guide").firstMatch
        XCTAssertTrue(guide.waitForExistence(timeout: 15))
        let saveAndOpen = app.buttons["plugd.shortcuts.saveAndOpen"].firstMatch
        reveal(saveAndOpen)
        XCTAssertTrue(saveAndOpen.isEnabled, "One explicit app can be exported")
        XCTAssertFalse(app.buttons["plugd.icons.advancedWebClips"].firstMatch.isHittable)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Download profile")).firstMatch.isHittable)
        XCTAssertEqual(app.state, .runningForeground)
        for external in [safari, shortcuts, settings] { XCTAssertNotEqual(external.state, .runningForeground) }
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "07b Explicit Phone artwork without Safari, profile or Shortcuts handoff"
        shot.lifetime = .keepAlways
        self.add(shot)
    }

    @MainActor
    func testThemeSearchClearsInPlaceAndRestoresBrowseWhenDone() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-plugd.autoCharge", "NO", "-plugd.liveActivity", "NO",
                               "-plugd.notifyFull", "NO", "-plugd.notify80", "NO"]
        app.launch()
        let welcome = app.buttons["plugd.welcome.apply"].firstMatch
        if welcome.waitForExistence(timeout: 5) { welcome.tap() }
        let themes = app.tabBars.buttons["Themes"].firstMatch
        XCTAssertTrue(themes.waitForExistence(timeout: 15) && themes.isHittable)
        themes.tap()
        let featured = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Featured:")).firstMatch
        let keyboard = app.keyboards.firstMatch
        let search = app.textFields["Search names, moods, colours"].firstMatch
        let clear = app.buttons["Clear theme search"].firstMatch
        func shot(_ label: String) {
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            a.name = label
            a.lifetime = .keepAlways
            add(a)
        }
        XCTAssertTrue(featured.waitForExistence(timeout: 15) && featured.isHittable)
        XCTAssertFalse(keyboard.exists, "Browsing must not focus the field on entry")
        shot("Themes startup poster before editing")
        XCTAssertTrue(search.waitForExistence(timeout: 15) && search.isHittable)
        search.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10))
        search.typeText("Black Iris")
        XCTAssertEqual(search.value as? String, "Black Iris")
        XCTAssertTrue(featured.waitForNonExistence(timeout: 10))
        let compactY = search.frame.midY
        XCTAssertTrue(clear.waitForExistence(timeout: 10) && clear.isHittable)
        clear.tap()
        XCTAssertTrue(clear.waitForNonExistence(timeout: 10), "The previous query must clear")
        XCTAssertTrue(search.isHittable && keyboard.exists, "The same input must stay reachable and focused")
        XCTAssertEqual(search.frame.midY, compactY, accuracy: 3)
        XCTAssertFalse(featured.exists, "The poster must stay hidden while the search is focused")
        shot("Clear keeps the same compact field and keyboard")
        search.typeText("City Neon")
        XCTAssertEqual(search.value as? String, "City Neon", "Typing must work without a second tap")
        let match = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "City Neon.")).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 10))
        let make = app.buttons["Make a theme"].firstMatch
        XCTAssertTrue(make.waitForExistence(timeout: 10) && make.isHittable)
        make.tap()
        let maker = app.navigationBars["New theme"].firstMatch
        XCTAssertTrue(maker.waitForExistence(timeout: 15))
        maker.buttons["Cancel"].tap()
        XCTAssertTrue(maker.waitForNonExistence(timeout: 15) && keyboard.waitForNonExistence(timeout: 10))
        XCTAssertEqual(search.value as? String, "City Neon", "Closing a sheet must retain the query but not reclaim focus")
        XCTAssertFalse(featured.exists)
        XCTAssertTrue(search.isHittable)
        search.tap()
        XCTAssertTrue(clear.waitForExistence(timeout: 10) && clear.isHittable)
        clear.tap()
        XCTAssertTrue(clear.waitForNonExistence(timeout: 10))
        search.typeText("\n")
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10))
        XCTAssertTrue(featured.waitForExistence(timeout: 10) && featured.isHittable, "The empty browse poster returns after editing")
        shot("Empty browse poster returns after Return")
        let home = app.tabBars.buttons["Home"].firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 10) && home.isHittable)
        home.tap()
        XCTAssertTrue(themes.isHittable)
        themes.tap()
        XCTAssertTrue(featured.waitForExistence(timeout: 10))
        XCTAssertFalse(keyboard.exists, "Returning to Themes must not restore the keyboard")
    }

    // This drives the new feature screens, not the separate Apple installer or editor.
    @MainActor
    func testSetupCheckpointRestoreCancelAndPersistence() {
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
            self.add(a)
        }
        func xDismiss(_ title: String) {
            touch(app.navigationBars[title].buttons["Done"].firstMatch)
        }
        func tab(_ title: String) {
            let button = app.tabBars.buttons[title].firstMatch
            if !button.isHittable { app.swipeDown() }
            touch(button)
        }
        func openSettings() {
            tab("Home")
            touch(app.buttons["Settings"].firstMatch)
            XCTAssertTrue(app.buttons["plugd.settings.checkpoint"].firstMatch.waitForExistence(timeout: 15))
        }
        func closeSettings(_ phase: String) {
            let settingsContent = app.buttons["plugd.settings.checkpoint"].firstMatch
            let close = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label == %@", "xmark", "Done")).firstMatch
            XCTAssertTrue(close.waitForExistence(timeout: 15) && close.isHittable)
            close.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            XCTAssertTrue(settingsContent.waitForNonExistence(timeout: 15), "Settings X must dismiss \(phase)")
            let homeSetup = app.buttons["plugd.home.setup"].firstMatch
            let homeHittable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND hittable == true"), object: homeSetup)
            XCTAssertEqual(XCTWaiter.wait(for: [homeHittable], timeout: 15), .completed, "Home is interactive after \(phase)")
        }
        func openCheckpoint() {
            openSettings()
            touch(app.buttons["plugd.settings.checkpoint"].firstMatch)
            XCTAssertTrue(app.navigationBars["Setup checkpoint"].waitForExistence(timeout: 20))
        }
        func closeCheckpoint() {
            let child = app.navigationBars["Setup checkpoint"].firstMatch
            xDismiss("Setup checkpoint")
            XCTAssertTrue(child.waitForNonExistence(timeout: 12), "Close the checkpoint sheet before dismissing its parent")
            closeSettings("after closing Setup checkpoint")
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
            if clear.exists {
                touch(clear)
                XCTAssertTrue(clear.waitForNonExistence(timeout: 10) && search.isHittable, "Clear must keep the focused search field reachable")
            }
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
        openSettings()
        closeSettings("without opening a child sheet")
        shot("05a Settings X returns to interactive Home")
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
        let confirm = app.buttons["Restore"].firstMatch
        touch(restore)
        XCTAssertTrue(confirm.waitForExistence(timeout: 12), "Opening Restore must present a confirmation")

        let cancel = app.buttons["Cancel"].firstMatch
        if cancel.exists && cancel.isHittable {
            cancel.tap()
        } else {
            // iOS can present confirmationDialog as a popover with no Cancel
            // button. Its accessibility hierarchy exposes a dismissal region.
            let dismissal = app.otherElements["PopoverDismissRegion"].firstMatch
            let popover = app.popovers.firstMatch
            XCTAssertTrue(dismissal.waitForExistence(timeout: 10) && popover.exists,
                          "The confirmation needs an accessible cancel affordance")
            let frame = app.frame
            let foundY: CGFloat? = [0.8, 0.15, 0.52].first { y in
                let point = CGPoint(x: frame.midX, y: frame.minY + y * frame.height)
                return dismissal.frame.contains(point) && !popover.frame.contains(point)
            }
            guard let outsideY = foundY else {
                XCTFail("No visible outside tap target for this confirmation")
                return
            }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: outsideY)).tap()
        }
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 12), "Cancel must dismiss the restore confirmation")
        closeCheckpoint()
        homeTheme("City Neon")
        noHandoff("Cancel must not change the current theme or open another app")

        openCheckpoint()
        touch(restore)
        XCTAssertTrue(confirm.waitForExistence(timeout: 12), "Restore confirmation must open again after cancellation")
        touch(confirm)
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(status.label, "Settings restored.")
        shot("06 Restored checkpoint after explicit confirmation")
        closeCheckpoint()
        app.terminate()
        app.launch()
        homeTheme("Black Iris")

        noHandoff("Checkpoint operations remain in Plugd")
        shot("07 Restored Black Iris after relaunch")
    }

    // This run covers the unsupported/device fallback. It does not call
    // Image Playground or claim that a fixture image was generated by AI.
    @MainActor
    func testCreateRealEntryAndImportWithoutAIDoesNotBreakExistingRoutes() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-plugd.autoCharge", "NO", "-plugd.liveActivity", "NO",
                               "-plugd.notifyFull", "NO", "-plugd.notify80", "NO"]
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        func named(_ id: String) -> XCUIElement {
            app.descendants(matching: .any).matching(identifier: id).firstMatch
        }
        func tap(_ item: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
            let found = item.waitForExistence(timeout: 10)
            if !found || !item.isHittable {
                for _ in 0..<5 where !item.isHittable { app.swipeUp() }
            }
            XCTAssertTrue(item.isHittable, "Cannot reach \(item.identifier.isEmpty ? item.label : item.identifier)", file: file, line: line)
            item.tap()
        }
        func go(_ title: String, file: StaticString = #filePath, line: UInt = #line) {
            let direct = app.tabBars.buttons[title].firstMatch
            if direct.waitForExistence(timeout: 4) && direct.isHittable { direct.tap(); return }
            app.swipeDown()
            if direct.exists && direct.isHittable { direct.tap(); return }
            let more = app.tabBars.buttons["More"].firstMatch
            tap(more, file: file, line: line)
            tap(app.staticTexts[title].firstMatch, file: file, line: line)
        }
        func shot(_ name: String) {
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            a.name = name
            a.lifetime = .keepAlways
            self.add(a)
        }
        func waitFor(_ item: XCUIElement, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
            XCTAssertTrue(item.waitForExistence(timeout: 20), message, file: file, line: line)
        }

        app.launch()
        let welcome = app.buttons["plugd.welcome.apply"].firstMatch
        if welcome.waitForExistence(timeout: 3) { welcome.tap() }
        go("Create")
        let prompt = named("plugd.create.prompt")
        waitFor(prompt, "The actual tab must expose prompting")
        if prompt.isEnabled {
            tap(prompt)
            prompt.typeText("Jade glass lighthouse")
        }
        let generate = named("plugd.create.generate")
        waitFor(generate, "Show the generation command even if this device cannot run it")
        let canGenerate = generate.isEnabled
        if !canGenerate {
            let availability = named("plugd.create.availability")
            waitFor(availability, "Unavailable generation must have an honest explanation")
            XCTAssertTrue(availability.label.contains("isn’t available"), "Explain the unavailable state")
            shot("08 Create explains unavailable Apple image generation")
        } else {
            let note = XCTAttachment(string: "Simulator reports Image Playground available; real generation was deliberately not invoked.")
            note.name = "Simulator capability boundary"
            note.lifetime = .keepAlways
            self.add(note)
            shot("08 Create prompt, generation intentionally not invoked")
        }
        XCTAssertFalse(named("plugd.create.preview").exists, "Typing alone must not fabricate a result")

        // Select one fixture from the real system picker. The runner inserts
        // this image with simctl addmedia; no simulator photo permissions are patched.
        let importPhoto = named("plugd.create.photo")
        tap(importPhoto)
        let photos = app.navigationBars["Photos"].firstMatch
        waitFor(photos, "Wait for Apple’s system picker, not underlying Plugd")
        // A Photos grid summary is also labeled "Photo, …" but isn't a tappable asset.
        // This identifier and element type both came from iOS 27.2's actual picker.
        let candidates = app.images.matching(identifier: "PXGGridLayout-Info")
            .matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Photo,"))
        let image = candidates.firstMatch // addmedia inserts the fresh QA PNG ahead of simulator stock
        waitFor(image, "The most recent fixture must be represented by an actual photo image")
        if image.isHittable {
            image.tap()
        } else {
            // Browser-like remote accessibility nodes may have a frame without a synthesized hit point.
            // Use actual element bounds on-screen, never a fixed grid coordinate.
            let frame = image.frame
            let screen = app.frame
            let center = CGPoint(x: frame.midX, y: frame.midY)
            XCTAssertFalse(frame.isEmpty)
            XCTAssertTrue(screen.contains(center), "The photo must be actually visible")
            app.coordinate(withNormalizedOffset: CGVector(
                dx: (center.x - screen.minX) / screen.width,
                dy: (center.y - screen.minY) / screen.height
            )).tap()
        }
        let addPhoto = app.navigationBars.buttons["Add"].firstMatch
        if addPhoto.exists && addPhoto.isHittable { addPhoto.tap() }
        let preview = named("plugd.create.preview")
        waitFor(preview, "A real selected photo should create a preview")
        let apply = named("plugd.create.apply")
        let name = named("plugd.create.name")
        waitFor(name, "A preview remains editable before it is applied")
        waitFor(apply, "The new theme must require deliberate confirmation")
        shot("09 Photo import preview without using Apple AI")
        tap(apply)
        let themeStatus = named("plugd.setup.themeStatus")
        waitFor(themeStatus, "A successfully imported theme should reach the native setup sheet")
        XCTAssertEqual(themeStatus.label, "New look")
        tap(app.buttons["plugd.setup.done"].firstMatch)
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertNotEqual(safari.state, .runningForeground)

        // Verify application without relying on the still displayed Create draft.
        app.terminate()
        app.launch()
        go("Home")
        let setup = app.buttons["plugd.home.setup"].firstMatch
        waitFor(setup, "Home setup remains reachable")
        tap(setup)
        waitFor(themeStatus, "Imported theme survives relaunch")
        XCTAssertEqual(themeStatus.label, "New look")
        tap(app.buttons["plugd.setup.done"].firstMatch)
        go("Themes")
        waitFor(app.textFields["Search names, moods, colours"].firstMatch, "Theme search remains reachable")
        go("Icons")
        waitFor(app.buttons["plugd.icons.appShortcut"].firstMatch, "The image-to-shortcut path remains reachable")
        tap(app.buttons["Add any app"].firstMatch)
        waitFor(app.navigationBars["Add an app"].firstMatch, "Existing optional custom icon editor must open")
        let choosePhoto = app.buttons["Choose a photo"].firstMatch
        waitFor(choosePhoto, "Icon artwork still accepts photos independently of AI")
        if canGenerate {
            waitFor(named("plugd.icons.generateArtwork"), "A supported simulator can display the optional icon art action")
        } else {
            waitFor(named("plugd.icons.generationUnavailable"), "Optional icon generation also explains unavailability")
            XCTAssertFalse(named("plugd.icons.generateArtwork").exists)
        }
        shot("10 Optional icon editor keeps its non-AI photo path")
        tap(app.navigationBars["Add an app"].buttons["Cancel"].firstMatch)
        go("Walls")
        waitFor(app.staticTexts["Wallpapers"].firstMatch, "Wallpapers remain reachable")
        go("Charge")
        waitFor(app.buttons["Show charging screen"].firstMatch, "Charging screen remains reachable")
        shot("11 Charging stays reachable with Create installed")
    }

    // Runs on an unplugged simulator with Live Activities disabled. This checks
    // the actual settings control/preview and persistence, not cable events.
    @MainActor
    func testChargeCardIconPickerPreviewAndPersistence() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-plugd.autoCharge", "NO", "-plugd.liveActivity", "NO",
                               "-plugd.notifyFull", "NO", "-plugd.notify80", "NO"]
        func tap(_ item: XCUIElement) {
            if !item.waitForExistence(timeout: 8) || !item.isHittable {
                for _ in 0..<8 where !item.isHittable { app.swipeUp() }
            }
            XCTAssertTrue(item.isHittable, "Missing reachable control \(item.identifier)")
            item.tap()
        }
        func capture(_ name: String) {
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            a.name = name
            a.lifetime = .keepAlways
            self.add(a)
        }
        func launchCharge() {
            app.launch()
            let welcome = app.buttons["plugd.welcome.apply"].firstMatch
            if welcome.waitForExistence(timeout: 3) { welcome.tap() }
            // Home's battery control is a second route even if Charge overflows the tab bar.
            let battery = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Battery ")).firstMatch
            tap(battery)
            XCTAssertTrue(app.buttons["Show charging screen"].firstMatch.waitForExistence(timeout: 20))
        }
        func picker() -> XCUIElement {
            app.descendants(matching: .any).matching(identifier: "charging-live-activity-icon").firstMatch
        }
        func choice(_ name: String) -> XCUIElement {
            app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", name)).firstMatch
        }
        func assertSelected(_ name: String) {
            let selector = picker()
            let matches = NSPredicate { _, _ in
                guard selector.exists else { return false }
                return selector.label == name || (selector.value as? String) == name
                    || selector.label.hasSuffix(", " + name)
            }
            let done = XCTNSPredicateExpectation(predicate: matches, object: selector)
            if XCTWaiter.wait(for: [done], timeout: 12) == .completed { return }

            // On releases exposing only the generic picker name, the native
            // menu still marks the selected action with an accessibility trait.
            tap(selector)
            let item = choice(name)
            XCTAssertTrue(item.waitForExistence(timeout: 10) && item.isSelected,
                          "Expected selected icon \(name), got \(selector.label) / \(String(describing: selector.value))")
            if item.isHittable { item.tap() } // close the menu without changing the value
        }

        launchCharge()
        let selector = picker()
        tap(selector)
        for name in ["Theme object", "Bolt", "Plug", "Battery"] {
            XCTAssertTrue(choice(name).waitForExistence(timeout: 10), "Missing charging icon: \(name)")
        }
        capture("12 Native charging icon options")
        tap(choice("Plug"))
        assertSelected("Plug")
        capture("13 Plug selected with inline charging badge preview")
        app.terminate()
        launchCharge()
        assertSelected("Plug")
        capture("14 Charging icon choice persisted after relaunch")
    }
}
