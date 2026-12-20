import XCTest

/// Tasarım incelemesi için her ana ekranın görüntüsünü alır.
/// CI bu görüntüleri xcresult'tan çıkarıp "screenshots" artifact'ı olarak saklar.
@MainActor
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    func testCaptureScreens() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-data"]
        // App Store görüntüleri için dil: TEST_RUNNER_SCREENSHOT_LANG=tr ile Türkçe.
        if let language = ProcessInfo.processInfo.environment["SCREENSHOT_LANG"], !language.isEmpty {
            app.launchArguments += ["-AppleLanguages", "(\(language))", "-AppleLocale", language]
        }
        app.launch()

        // Classic: birkaç hamle.
        openTab(app, "Games", index: 1)
        app.buttons["launcher.classic.newGame"].tap()
        let classic = app.descendants(matching: .any)["classic.board"]
        XCTAssertTrue(classic.waitForExistence(timeout: 5))
        for _ in 0..<4 {
            classic.swipeLeft(); classic.swipeDown(); classic.swipeRight(); classic.swipeDown()
        }
        sleep(1)
        capture(app, "03-classic")
        app.buttons["game.pause"].tap()
        sleep(1)
        capture(app, "04-classic-paused")
        app.buttons["pause.menu"].tap()

        // Connect.
        app.buttons["launcher.connect.newGame"].tap()
        let connect = app.descendants(matching: .any)["connect.board"]
        XCTAssertTrue(connect.waitForExistence(timeout: 5))
        let start = connect.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.1))
        start.press(forDuration: 0.05, thenDragTo: connect.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.1)))
        sleep(1)
        capture(app, "05-connect")
        app.buttons["game.menu"].tap()

        // Drop: birkaç blok bırak.
        app.buttons["launcher.drop.newGame"].tap()
        let drop = app.descendants(matching: .any)["drop.board"]
        XCTAssertTrue(drop.waitForExistence(timeout: 5))
        for x in [0.15, 0.85, 0.5, 0.3, 0.7, 0.5, 0.2, 0.8, 0.45, 0.55] {
            drop.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.3)).tap()
            Thread.sleep(forTimeInterval: 0.55)
        }
        sleep(2)
        capture(app, "06-drop")
        app.buttons["game.menu"].tap()

        capture(app, "02-games")
        openTab(app, "Home", index: 0)
        sleep(1)
        capture(app, "01-home")
        openTab(app, "Statistics", index: 2)
        sleep(1)
        capture(app, "07-statistics")
        openTab(app, "Settings", index: 3)
        sleep(1)
        capture(app, "08-settings")
    }

    /// iPhone'da alt sekme çubuğu; iPadOS 18+'da üstte yüzen sekme çubuğu.
    private func openTab(_ app: XCUIApplication, _ label: String, index: Int) {
        let bar = app.tabBars.buttons
        if bar.count > index {
            bar.element(boundBy: index).tap()
        } else {
            app.buttons[label].firstMatch.tap()
        }
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
