import XCTest

/// Uçtan uca duman testi: Classic oyununu aç, oyna, uygulamayı kapat-aç, kaldığın yerden devam et.
@MainActor
final class ClassicSmokeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testPlaySaveAndResume() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-data"]
        app.launch()
        app.tabBars.buttons.element(boundBy: 1).tap()   // Oyunlar sekmesi

        app.buttons["launcher.classic.newGame"].tap()
        let board = app.descendants(matching: .any)["classic.board"]
        XCTAssertTrue(board.waitForExistence(timeout: 5))

        for _ in 0..<4 {
            board.swipeLeft()
            board.swipeUp()
            board.swipeRight()
            board.swipeDown()
        }

        XCTAssertTrue(app.buttons["classic.undo"].isEnabled, "Hamle yapıldıktan sonra Undo etkin olmalı")

        app.buttons["game.menu"].tap()
        XCTAssertTrue(app.buttons["launcher.classic.continue"].waitForExistence(timeout: 3))

        // Uygulamayı kapat ve yeniden aç: kayıt korunmalı.
        app.terminate()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        app.tabBars.buttons.element(boundBy: 1).tap()   // Oyunlar sekmesi

        let continueButton = app.buttons["launcher.classic.continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 5))
        continueButton.tap()
        XCTAssertTrue(board.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["classic.undo"].isEnabled, "Undo geçmişi de kayıtla birlikte geri gelmeli")
    }

    func testPauseAndResume() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-data"]
        app.launch()
        app.tabBars.buttons.element(boundBy: 1).tap()   // Oyunlar sekmesi

        app.buttons["launcher.classic.newGame"].tap()
        app.buttons["game.pause"].tap()
        let resume = app.buttons["pause.resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 3))
        resume.tap()
        XCTAssertFalse(resume.exists)
    }
}
