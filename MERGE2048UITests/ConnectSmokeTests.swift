import XCTest

/// Connect 2248 duman testi: aç, sürükle, duraklat, menüye dön, kaldığın yerden devam et.
@MainActor
final class ConnectSmokeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testOpenDragPauseAndResume() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-data"]
        app.launch()
        app.tabBars.buttons.element(boundBy: 1).tap()   // Oyunlar sekmesi

        app.buttons["launcher.connect.newGame"].tap()
        let board = app.descendants(matching: .any)["connect.board"]
        XCTAssertTrue(board.waitForExistence(timeout: 5))

        // Tahtanın çeşitli yerlerinde kısa sürüklemeler: geçerli bir bağlantı olursa uygulanır,
        // olmazsa reddedilir. Her iki durumda da uygulama kararlı kalmalı.
        let points: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0.1, 0.1, 0.3, 0.1), (0.1, 0.1, 0.1, 0.3), (0.1, 0.1, 0.3, 0.3),
            (0.5, 0.5, 0.7, 0.5), (0.5, 0.5, 0.5, 0.7), (0.9, 0.9, 0.7, 0.7),
        ]
        for (x1, y1, x2, y2) in points {
            let start = board.coordinate(withNormalizedOffset: CGVector(dx: x1, dy: y1))
            let end = board.coordinate(withNormalizedOffset: CGVector(dx: x2, dy: y2))
            start.press(forDuration: 0.05, thenDragTo: end)
        }

        app.buttons["game.pause"].tap()
        let resume = app.buttons["pause.resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 3))
        resume.tap()

        app.buttons["game.menu"].tap()
        XCTAssertTrue(app.buttons["launcher.connect.newGame"].waitForExistence(timeout: 3))
    }
}
