import XCTest

final class PlugdMixerTests: XCTestCase {
    @MainActor
    func testRealEntryAndChargingPreview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "home", "-snapTheme", "tokyoNeon"]
        app.launch()
        func recordState() {
            let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screenshot.name = "Simulator screen"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            let state = "App state: \(app.state.rawValue)\n\(app.debugDescription)"
            print(state)
            let hierarchy = XCTAttachment(string: state)
            hierarchy.name = "App accessibility tree"
            hierarchy.lifetime = .keepAlways
            add(hierarchy)
        }
        func require(_ condition: Bool, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
            if !condition { recordState() }
            XCTAssertTrue(condition, message, file: file, line: line)
        }
        require(app.wait(for: .runningForeground, timeout: 25), "Plugd must stay in the foreground.")
        let themes = app.tabBars.firstMatch.buttons["Themes"]
        require(themes.waitForExistence(timeout: 20), "The normal Home tab bar must appear.")
        themes.tap()
        let openMixer = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Mix themes")).firstMatch
        for _ in 0..<4 where !openMixer.isHittable { app.swipeUp() }
        require(openMixer.isHittable, "Scroll Themes to the real Mix themes card.")
        openMixer.tap()
        require(app.buttons["Save + use"].waitForExistence(timeout: 20), "The mixer sheet must open.")

        let charging = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Charging")).firstMatch
        if !charging.isHittable {
            let picker = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Theme component")).firstMatch
            require(picker.isHittable, "The adaptive Theme component menu or Charging segment must be visible.")
            picker.tap()
        }
        require(charging.waitForExistence(timeout: 15), "Charging must be present in the component picker.")
        charging.tap()
        for name in ["Pulse Orb", "Rings"] {
            let tile = app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
            for _ in 0..<5 where !tile.isHittable {
                let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.82, dy: 0.89))
                let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.89))
                start.press(forDuration: 0.05, thenDragTo: end)
            }
            require(tile.isHittable, "\(name) must be reachable in the charging choices.")
            tile.tap()
            let updated = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Charging preview: " + name)).firstMatch
            require(updated.waitForExistence(timeout: 15), "\(name) must update the live preview.")
        }
        let icons = app.segmentedControls.buttons["Icons"].firstMatch
        require(icons.isHittable, "Standard text size exposes the Icons segment.")
        icons.tap()
        let iconsPreview = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Icons preview")).firstMatch
        require(iconsPreview.waitForExistence(timeout: 15), "The full icons preview must load on explicit selection.")
        recordState()
    }
}
