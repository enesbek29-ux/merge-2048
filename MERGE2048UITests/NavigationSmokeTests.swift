import XCTest

/// Sekmeler arasında gezinme ve ana sayfadan oyun açma.
@MainActor
final class NavigationSmokeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTabsAndQuickPlay() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-data"]
        app.launch()

        let tabs = app.tabBars.buttons
        XCTAssertTrue(app.descendants(matching: .any)["home.dailyGoal"].waitForExistence(timeout: 5))

        tabs.element(boundBy: 2).tap()
        XCTAssertTrue(app.descendants(matching: .any)["stats.achievements"].waitForExistence(timeout: 3))

        tabs.element(boundBy: 3).tap()
        XCTAssertTrue(app.switches["settings.sound"].waitForExistence(timeout: 3))

        tabs.element(boundBy: 0).tap()
        app.buttons["home.play.classic"].tap()
        let board = app.descendants(matching: .any)["classic.board"]
        XCTAssertTrue(board.waitForExistence(timeout: 5))
        board.swipeLeft()
        board.swipeUp()

        app.buttons["game.menu"].tap()
        // Oyun kaydedildi: ana sayfada "Devam et" kartı görünür.
        let found = app.buttons["home.continue"].waitForExistence(timeout: 6)
        if !found { print("UI-TREE-BEGIN\n\(app.debugDescription)\nUI-TREE-END") }
        XCTAssertTrue(found)
    }
}
