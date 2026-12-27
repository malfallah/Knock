import XCTest

/// A walk through the test app on a simulator, where no gated app is installed.
@MainActor
final class ProbeUITests: XCTestCase {
    func testWalkThrough() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        // The simulator does not always show this question. The app must work either way.
        if allow.waitForExistence(timeout: 15) { allow.tap() }
        // The simulator can show a second question, for alarms.
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        XCTAssertEqual(app.staticTexts["status"].label, "The gate is closed")
        snap(app, "1 start")

        // The app cannot open, so the pass must be taken back.
        app.buttons["Start pass and open Instagram"].tap()
        let alert = app.alerts["Something went wrong"]
        XCTAssertTrue(alert.waitForExistence(timeout: 30))
        snap(app, "2 not installed")
        alert.buttons["OK"].tap()
        XCTAssertEqual(app.staticTexts["status"].label, "The gate is closed")
        XCTAssertTrue(app.staticTexts["Pass ended by hand"].exists)

        // Any app can be added, also one the app has never heard of.
        app.buttons["Choose apps"].tap()
        let search = app.searchFields["Any app name"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("My Game")
        app.buttons["Add My Game"].tap()
        XCTAssertTrue(app.buttons["Remove My Game"].waitForExistence(timeout: 10))
        app.buttons["Remove Instagram"].tap()
        XCTAssertTrue(app.buttons["Add Instagram"].waitForExistence(timeout: 10))
        snap(app, "2b choose apps")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Start pass and open TikTok"].waitForExistence(timeout: 10))

        let aiButton = app.buttons["Test 6 reasons"]
        app.swipeUp()
        aiButton.tap()
        XCTAssertTrue(app.staticTexts["ai-summary"].waitForExistence(timeout: 120))
        snap(app, "3 AI")
        app.swipeUp()
        snap(app, "4 log")

        // Everything is still there after a restart.
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["Pass ended by hand"].exists)
    }

    private func snap(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        // The same screen as text, so it can be read in the build log.
        let text = XCTAttachment(string: app.debugDescription)
        text.name = "\(name).txt"
        text.lifetime = .keepAlways
        add(text)
    }
}
