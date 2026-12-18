import XCTest

final class PlugdPaperWhiteTests: XCTestCase {
    @MainActor
    func testPaperWhiteAndEspressoBigDigits() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for theme in ["paperWhite", "espresso"] {
            app.terminate()
            // Live backdrop is the product default and matches the Wave 2 before captures.
            app.launchArguments = ["-snapshot", "charging", "-snapTheme", theme,
                                   "-plugd.chargeStyle", "digits", "-plugd.liveCharging", "YES",
                                   "-plugd.notifyFull", "NO", "-plugd.notify80", "NO"]
            app.launch()
            let battery = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@", "Battery level"))
            let found = battery.firstMatch.waitForExistence(timeout: 50)
            // Stabilize the normal three-second timer before comparing the graphic.
            Thread.sleep(forTimeInterval: 5)
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = "charging-\(theme)"
            shot.lifetime = .keepAlways
            add(shot)
            XCTAssertTrue(found, "Missing Big Digits semantic in \(theme)")
            XCTAssertEqual(app.state, .runningForeground)
            XCTAssertEqual(app.frame.size, CGSize(width: 375, height: 812))
            XCTAssertEqual(battery.count, 1)
            let percent = app.descendants(matching: .any)
                .matching(NSPredicate(format: "value == %@ OR label == %@", "64 percent", "64 percent"))
            XCTAssertEqual(percent.count, 1)
            XCTAssertEqual(battery.firstMatch.value as? String, "64 percent")
            XCTAssertFalse(app.buttons["charging-close"].exists)
        }
    }
}
