import XCTest

final class PlugdApplyTests: XCTestCase {
    @MainActor
    func testDisclosureAndStickyStartFitOnIPhone12Mini() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "apply-all", "-snapTheme", "tokyoNeon"]
        app.launch()

        func snapshot(_ name: String) {
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }
        func require(_ condition: Bool, _ reason: String, file: StaticString = #filePath, line: UInt = #line) {
            if !condition {
                snapshot("Failure")
                print(app.debugDescription)
            }
            XCTAssertTrue(condition, reason, file: file, line: line)
        }

        let start = app.buttons["Start setup"]
        require(start.waitForExistence(timeout: 40) && start.isHittable, "Start setup must be visible when Apply opens.")
        let viewport = app.frame
        print("Exact 12 mini Apply viewport: \(viewport.width)×\(viewport.height) points")
        require(viewport.width <= 375 && viewport.height <= 812, "The test must really render at an iPhone 12 mini viewport.")

        let optionsLabel = NSPredicate(format: "label BEGINSWITH %@", "Setup options")
        let button = app.buttons.matching(optionsLabel).firstMatch
        let label = app.staticTexts.matching(optionsLabel).firstMatch
        let options = button.exists ? button : label
        let row = app.staticTexts["Theme and charging screen"].firstMatch
        let photo = app.switches["Use real photo icons"]
        require(options.isHittable && options.frame.maxY < row.frame.minY, "Collapsed options must be visible before the first checklist row.")
        require(!photo.isHittable, "Optional controls must start collapsed.")
        snapshot("01 12 mini Setup options collapsed")

        let bounds = options.frame
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
            .withOffset(CGVector(dx: bounds.maxX - 13, dy: bounds.midY)).tap()
        if !photo.waitForExistence(timeout: 7) { options.tap() }
        require(photo.waitForExistence(timeout: 15) && photo.isHittable, "The bottom option should be reachable as soon as the disclosure expands.")
        require(start.isHittable && photo.frame.maxY < start.frame.minY - 3, "Every option must fit above the visible sticky Start action.")
        let live = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Also save a live Lock Screen")).firstMatch
        require(live.isHittable, "The Live Photo choice must be visible alongside the icon choice.")
        snapshot("02 12 mini Setup options expanded and Start visible")
        // Do not start Apply, request Photos, open Safari, or install a profile in a layout test.
    }
}
