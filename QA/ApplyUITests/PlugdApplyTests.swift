import XCTest

final class PlugdApplyTests: XCTestCase {
    @MainActor
    func testSetupOptionsAreOptionalVisibleAndApplyTheChosenIconStyle() {
        continueAfterFailure = false
        let app = XCUIApplication()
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
                print(app.debugDescription)
            }
            XCTAssertTrue(condition, reason, file: file, line: line)
        }
        func tap(_ element: XCUIElement, inset: CGFloat = 24) {
            let bounds = element.frame
            let point = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
                .withOffset(CGVector(dx: bounds.maxX - inset, dy: bounds.midY))
            point.tap()
        }

        let start = app.buttons["Start setup"]
        require(start.waitForExistence(timeout: 30) && start.isHittable, "Start setup must remain visible.")
        let disclosureLabel = NSPredicate(format: "label BEGINSWITH %@", "Setup options")
        let disclosureButton = app.buttons.matching(disclosureLabel).firstMatch
        let disclosureText = app.staticTexts.matching(disclosureLabel).firstMatch
        let disclosure = disclosureButton.exists ? disclosureButton : disclosureText
        require(disclosure.isHittable && disclosure.frame.midY < app.frame.midY, "Optional setup choices must be discoverable above the checklist.")
        let photo = app.switches["Use real photo icons"]
        let live = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Also save a live Lock Screen")).firstMatch
        require(!photo.isHittable && !live.isHittable, "Options should start collapsed.")
        screenshot("01 Collapsed options visible before checklist")
        disclosure.tap()

        require(photo.waitForExistence(timeout: 12) && photo.isHittable && photo.frame.maxY < app.frame.maxY - 115, "Photo icon choice must be fully visible without scrolling.")
        require((photo.value as? String) == "1" && (live.value as? String) == "1", "Existing icon and Live Photo defaults must stay on.")
        require(start.isHittable, "The primary action must stay visible with options expanded.")
        screenshot("02 Expanded options and sticky Start")
        tap(photo)
        let photoOff = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "0"), object: photo)
        require(XCTWaiter.wait(for: [photoOff], timeout: 10) == .completed, "The visible photo switch must accept an opt-out.")
        disclosure.tap()
        require(!photo.isHittable && start.isHittable, "Collapse must hide optional controls, not the primary action.")
        start.tap()

        let photosHelp = app.buttons["Open Settings"]
        require(photosHelp.waitForExistence(timeout: 20), "Denied Photos access must present Open Settings.")
        require(app.state == .runningForeground && safari.state != .runningForeground, "Starting with optional styles changed must not open Safari.")
        screenshot("03 Denied Photos does not open Safari")
    }
}
