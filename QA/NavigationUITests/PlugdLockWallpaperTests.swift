import XCTest

final class PlugdLockWallpaperTests: XCTestCase {
    @MainActor
    func testMatchaUsesPrimaryLockAndExposesScrapbook() {
        audit("matcha", "Matcha", extra: "Scrapbook")
    }

    @MainActor
    func testSignalCoastKeepsNonScrapbookAlternateVisible() {
        audit("signalCoast", "Signal Coast", extra: "Alternate")
    }

    @MainActor
    private func audit(_ theme: String, _ name: String, extra: String) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "theme-detail", "-snapTheme", theme]
        app.launch()
        defer { capture("\(name) - final") }

        let lock = app.buttons["Lock Screen"]
        XCTAssertTrue(app.staticTexts[name].firstMatch.waitForExistence(timeout: 45))
        XCTAssertTrue(lock.waitForExistence(timeout: 15))
        lock.tap()
        XCTAssertTrue(lock.wait(for: \.isSelected, toEqual: true, timeout: 10))
        XCTAssertTrue(app.buttons["Put on my phone"].isHittable)
        capture("\(name) - detail primary Lock")

        let alternate = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", extra)).firstMatch
        for _ in 0..<5 where !alternate.isHittable {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.42, dy: 0.71))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.42, dy: 0.27))
            start.press(forDuration: 0.1, thenDragTo: end)
        }
        XCTAssertTrue(alternate.isHittable, "The separately saveable \(extra) must be on screen after scrolling.")
        capture("\(name) - separately visible \(extra)")
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
