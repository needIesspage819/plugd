import XCTest

final class PlugdThemeSearchRecoveryTests: XCTestCase {
    private let searchLabel = "Search names, moods, colours"

    @MainActor
    func testSearchAllKeepsQueryAndFindsTheTheme() {
        continueAfterFailure = false
        let app = launchAtFilteredNoResults()
        let search = app.textFields[searchLabel]
        let broaden = app.buttons["Search all themes"]

        reveal(broaden, in: app)
        snapshot("Filtered search correctly shows no matches")
        broaden.tap()

        XCTAssertEqual(search.value as? String, "Kiln Court", "Broadening must keep the typed query.")
        XCTAssertTrue(app.staticTexts["All themes"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts["No matching themes"].exists)
        assertThemeCard("Kiln Court", in: app)
        snapshot("Search all themes retains Kiln Court")
    }

    @MainActor
    func testClearSearchKeepsFavouritesAndRestoresTheList() {
        continueAfterFailure = false
        let app = launchAtFilteredNoResults()
        let search = app.textFields[searchLabel]
        let clear = app.buttons["Clear search"]

        reveal(clear, in: app)
        clear.tap()

        let remaining = search.value as? String ?? ""
        XCTAssertTrue(remaining.isEmpty || remaining == searchLabel, "Clear must remove the typed query.")
        let favourites = app.buttons["Favourites"].firstMatch
        let selected = NSPredicate { _, _ in favourites.exists && favourites.isSelected }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: selected, object: nil)], timeout: 15),
                       .completed, "Clear search must leave the Favourites filter selected.")
        XCTAssertFalse(app.staticTexts["No matching themes"].exists)
        XCTAssertFalse(app.staticTexts["No favourites yet"].exists)
        assertThemeCard("Night Owl", in: app)
        XCTAssertTrue(app.buttons["Remove Night Owl from favourites"].waitForExistence(timeout: 12),
                      "Night Owl must still have its saved-favourite action.")
        snapshot("Clear search keeps Favourites and restores Night Owl")
    }

    @MainActor
    private func launchAtFilteredNoResults() -> XCUIApplication {
        let app = XCUIApplication()
        // Snapshot mode supplies the gallery's last three built-ins as favourites, including
        // Night Owl but not Kiln Court. No Photos, login, real profile or persisted test-user data.
        app.launchArguments = ["-snapshot", "themes", "-snapTheme", "neonVolt"]
        app.launch()
        XCTAssertEqual(app.frame.size, CGSize(width: 375, height: 812),
                       "Expected the actual iPhone 12 mini viewport.")

        let search = app.textFields[searchLabel]
        XCTAssertTrue(search.waitForExistence(timeout: 45), "The Themes search field must load.")
        reveal(search, in: app)
        search.tap()
        search.typeText("Kiln Court")
        XCTAssertTrue(app.buttons["Clear theme search"].waitForExistence(timeout: 15),
                      "The search field X must have a meaningful accessibility label.")

        let favourites = app.buttons["Favourites"].firstMatch
        reveal(favourites, in: app)
        favourites.tap()
        XCTAssertTrue(app.staticTexts["No matching themes"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Nothing in Favourites matches this search."].exists)
        XCTAssertFalse(app.staticTexts["No favourites yet"].exists,
                       "A filtered miss must not claim the saved collection is empty.")
        return app
    }

    @MainActor
    private func assertThemeCard(_ name: String, in app: XCUIApplication,
                                 file: StaticString = #filePath, line: UInt = #line) {
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ".")).firstMatch
        let title = app.staticTexts[name].firstMatch
        if !card.exists && !title.exists {
            scrollInContent(app)
        }
        XCTAssertTrue(card.waitForExistence(timeout: 12) || title.exists,
                      "\(name) must appear as a result.", file: file, line: line)
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication,
                        file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<4 where !element.isHittable { scrollInContent(app) }
        XCTAssertTrue(element.isHittable, "The expected control must be reachable.", file: file, line: line)
    }

    @MainActor
    private func snapshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    private func scrollInContent(_ app: XCUIApplication) {
        // Start above the keyboard and far from the system's Home gesture area.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.48))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.23))
        start.press(forDuration: 0.08, thenDragTo: end)
    }
}
