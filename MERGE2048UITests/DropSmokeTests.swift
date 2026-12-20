import XCTest

/// Drop Mode duman testi: aç, nişan alıp birkaç blok bırak, duraklat, menüye dön.
@MainActor
final class DropSmokeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testDropBlocksPauseAndReturn() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-data"]
        app.launch()
        app.tabBars.buttons.element(boundBy: 1).tap()   // Oyunlar sekmesi

        app.buttons["launcher.drop.newGame"].tap()
        let board = app.descendants(matching: .any)["drop.board"]
        XCTAssertTrue(board.waitForExistence(timeout: 5))

        for x in [0.2, 0.5, 0.8, 0.5, 0.3] {
            let start = board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            let end = board.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.3))
            start.press(forDuration: 0.05, thenDragTo: end)
            Thread.sleep(forTimeInterval: 0.6)
        }
        XCTAssertTrue(app.buttons["drop.undo"].isEnabled)

        app.buttons["game.pause"].tap()
        let resume = app.buttons["pause.resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 3))
        resume.tap()

        app.buttons["game.menu"].tap()
        XCTAssertTrue(app.buttons["launcher.drop.continue"].waitForExistence(timeout: 3))
    }
}
