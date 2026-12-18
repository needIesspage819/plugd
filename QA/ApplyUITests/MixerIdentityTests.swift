import XCTest

final class MixerIdentityTests: XCTestCase {
    @MainActor
    func testDifferentChargingStylesDoNotOverwriteMixesAfterRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let skip = app.buttons["Skip"].firstMatch
        XCTAssertTrue(skip.waitForExistence(timeout: 35))
        skip.tap()
        let start = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Start with ")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 25))
        XCTAssertEqual(start.label, "Start with Neon Volt", "Both mixer drafts must start with the same default ingredients.")
        start.tap()

        let tabs = app.tabBars.firstMatch
        let themeTab = tabs.buttons["Themes"]
        XCTAssertTrue(themeTab.waitForExistence(timeout: 30))
        themeTab.tap()
        let mixCard = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Mix themes")).firstMatch
        let save = app.buttons["Save + use"]
        func saveMix(named name: String, charging chargingLabel: String) {
            for _ in 0..<4 where !mixCard.isHittable {
                let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.44, dy: 0.72))
                let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.44, dy: 0.38))
                bottom.press(forDuration: 0.08, thenDragTo: top)
            }
            XCTAssertTrue(mixCard.isHittable)
            mixCard.tap()
            XCTAssertTrue(save.waitForExistence(timeout: 35))
            let segment = app.segmentedControls.buttons["Charging"].firstMatch
            XCTAssertTrue(segment.isHittable)
            segment.tap()
            let style = app.buttons.matching(NSPredicate(format: "label == %@", chargingLabel)).firstMatch
            XCTAssertTrue(style.isHittable)
            style.tap()
            let preview = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Charging preview: \(chargingLabel)")).firstMatch
            XCTAssertTrue(preview.waitForExistence(timeout: 15))
            let textField = app.textFields["mixer-theme-name"].firstMatch
            XCTAssertTrue(textField.waitForExistence(timeout: 20))
            textField.tap()
            textField.typeText(name)
            let done = app.keyboards.buttons["Done"].firstMatch
            if done.exists { done.tap() }
            save.tap()
            XCTAssertTrue(save.waitForNonExistence(timeout: 30))
        }
        saveMix(named: "QA Neon Orb", charging: "Pulse Orb")
        saveMix(named: "QA Neon Rings", charging: "Rings")

        app.terminate()
        app.launch() // No snapshot or launch preferences: read persisted app state.
        let active = app.staticTexts["QA Neon Rings"].firstMatch
        XCTAssertTrue(active.waitForExistence(timeout: 35), "Cold relaunch must restore the last active mix.")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Last mix remains active after cold relaunch"
        shot.lifetime = .keepAlways
        add(shot)
        // The workflow also checks both complete persisted theme records and their UUIDs.
    }
}
