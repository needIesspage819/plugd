import XCTest

final class PlugdMixerTests: XCTestCase {
    @MainActor
    func testRealEntryWithStableMixer() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "home", "-snapTheme", "tokyoNeon"]
        app.launch()
        defer {
            let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screenshot.name = "Final simulator screen"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            let tree = app.debugDescription
            print("Final app accessibility tree:\n\(tree)")
            let hierarchy = XCTAttachment(string: tree)
            hierarchy.name = "Final app accessibility tree"
            hierarchy.lifetime = .keepAlways
            add(hierarchy)
        }
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "Plugd must stay in the foreground.")
        let themes = app.tabBars.firstMatch.buttons["Themes"]
        XCTAssertTrue(themes.waitForExistence(timeout: 20), "The normal Home tab bar must appear.")
        themes.tap()
        let openMixer = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Mix themes")).firstMatch
        for _ in 0..<4 where !openMixer.isHittable { app.swipeUp() }
        XCTAssertTrue(openMixer.isHittable, "Scroll Themes to the real Mix themes card.")
        openMixer.tap()
        XCTAssertTrue(app.buttons["Save + use"].waitForExistence(timeout: 20), "The mixer sheet must open.")
        XCTAssertTrue(app.buttons["Wallpaper"].waitForExistence(timeout: 12), "Wallpaper must appear in the stable mixer.")
        XCTAssertEqual(app.state, .runningForeground, "Plugd must stay foreground after mixer presentation.")
    }
}
