import XCTest

/// A walk through every screen on a simulator, where no gated app is installed
/// and the model does not run.
@MainActor
final class WalkThrough: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// The first start, a talk that ends in a pass, and what is left after a restart.
    func test1SetupTalkAndPass() {
        launch(["COACH_RESET": "1", "COACH_HOUR": "12", "COACH_SCRIPT": "1"], isSetUp: false)
        expect("title", "Set up once")
        snap("01 setup")
        app.buttons["Allow"].tap()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        // The simulator does not always show these questions. The app must work either way.
        for _ in 0..<2 where system.waitForExistence(timeout: 6) { system.tap() }

        app.buttons["Choose apps"].tap()
        expect("title", "Your apps")
        app.textFields["Any app name"].tap()
        app.typeText("My Game")
        app.buttons["Add My Game"].tap()
        XCTAssertTrue(app.buttons["Remove My Game"].waitForExistence(timeout: 5))
        for name in ["Instagram", "TikTok", "YouTube"] { app.buttons["Remove \(name)"].tap() }
        XCTAssertTrue(app.buttons["Add Instagram"].waitForExistence(timeout: 5))
        snap("02 apps")
        app.buttons["Back"].tap()
        expect("title", "Set up once")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        app.buttons["Done"].tap()

        expect("title", "30 minutes left")
        expect("detail", "3 passes, up to 10 minutes each")
        snap("03 home")
        app.buttons["Check in"].tap()
        expect("gatekeeper", "What are you going in for?")
        snap("04 check in")
        say("ask Checking what exactly?")
        expect("gatekeeper", "Checking what exactly?")
        say("allow Reply, then come back.")
        expect("gatekeeper", "Fair. 6 minutes.")
        expect("reply", "Reply, then come back.")
        snap("05 allowed")
        app.buttons["Open the door"].tap()

        expect("title", "6 minutes left")
        expect("detail", "Open My Game yourself now")
        snap("06 pass")
        app.buttons["Finish early"].tap()
        expectStart("title", "Closed until")
        expect("detail", "A short rest between passes. 2 passes left.")
        snap("07 waiting")

        app.terminate()
        launch(["COACH_HOUR": "12"])
        expectStart("title", "Closed until")
    }

    func test2DeniedAndNotInstalled() {
        launch(["COACH_RESET": "1", "COACH_HOUR": "12", "COACH_SCRIPT": "1"])
        app.buttons["Check in"].tap()
        say("deny Boredom passes on its own.")
        expect("gatekeeper", "Not now.")
        snap("08 denied")
        app.buttons["See your tree"].tap()
        expect("title", "Plant a tree")
        app.buttons["Back"].tap()

        // The app is not installed, so the pass must be taken back.
        app.buttons["Check in"].tap()
        say("allow Fine.")
        app.buttons["Open the door"].tap()
        let alert = app.alerts["Something went wrong"]
        XCTAssertTrue(alert.waitForExistence(timeout: 20))
        alert.buttons["OK"].tap()
        expect("title", "30 minutes left")
        expect("detail", "3 passes, up to 10 minutes each")
    }

    func test3Bedtime() {
        launch(["COACH_RESET": "1", "COACH_HOUR": "23", "COACH_SCRIPT": "1"])
        expectStart("title", "Closed until 6:30")
        snap("09 bedtime")
        app.buttons["Emergency pass, 1 left"].tap()
        let open = app.buttons["Open Instagram"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        snap("10 emergency")
        open.tap()
        let alert = app.alerts["Something went wrong"]
        XCTAssertTrue(alert.waitForExistence(timeout: 20))
        alert.buttons["OK"].tap()
        XCTAssertTrue(app.buttons["Emergency pass, 1 left"].waitForExistence(timeout: 5))
    }

    func test4TreeAndGrove() {
        launch(["COACH_DAYS": "4", "COACH_HOUR": "12"])
        app.buttons["Tree"].tap()
        expect("title", "4 of 7 days kept")
        sleep(2)
        snap("11 tree")
        app.buttons["Grove"].tap()
        expect("title", "No trees yet")

        app.terminate()
        launch(["COACH_DAYS": "21", "COACH_HOUR": "12"])
        expect("title", "Your tree is grown")
        sleep(1)
        snap("12 grown")
        app.buttons["Back"].tap()
        expect("title", "0 of 7 days kept")
        app.buttons["Grove"].tap()
        expect("title", "3 trees grown")
        sleep(3)
        snap("13 grove")

        app.terminate()
        launch(["COACH_RESET": "1", "COACH_HOUR": "12"])
        app.buttons["Tree"].tap()
        sleep(1)
        snap("14 plant")
        app.buttons["14 days"].tap()
        app.buttons["Plant it"].tap()
        expect("title", "0 of 14 days kept")
        app.buttons["Back"].tap()
        app.buttons["Rules"].tap()
        expect("title", "The rules")
        snap("15 rules")
        app.buttons["Setup"].tap()
        app.buttons["Check-up"].tap()
        expect("title", "Check-up")
        XCTAssertTrue(app.staticTexts["ai-state"].exists)
        snap("16 check-up")
    }

    /// Without the model, a minute of waiting leads to a short pass.
    func test5GatekeeperCannotAnswer() {
        launch(["COACH_RESET": "1", "COACH_HOUR": "12"])
        app.buttons["Check in"].tap()
        say("Reply to Sam about dinner")
        expect("gatekeeper", "The gatekeeper can't answer now.", timeout: 45)
        snap("17 waiting for a pass")
        expect("gatekeeper", "Fair. 5 minutes.", timeout: 80)
    }

    func test6VeryLargeText() {
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        launch(["COACH_RESET": "1", "COACH_HOUR": "12", "COACH_SCRIPT": "1"])
        expect("title", "30 minutes left")
        snap("18 large home")
        app.buttons["Check in"].tap()
        say("ask Checking what exactly, and when are you done?")
        expect("gatekeeper", "Checking what exactly, and when are you done?")
        snap("19 large talk")
        app.buttons["Close"].tap()
        app.buttons["Rules"].tap()
        snap("20 large rules")
    }

    #if FOQOS
    /// Without the shortcut, there must be a clear message and no pass.
    func test7FoqosShortcutMissing() {
        launch(["COACH_RESET": "1", "COACH_HOUR": "12", "COACH_SCRIPT": "1", "COACH_REAL_LOCK": "1"])
        app.buttons["Check in"].tap()
        say("allow Fine.")
        app.buttons["Open the door"].tap()
        sleep(12)
        let other = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        other.name = "21 shortcuts"
        other.lifetime = .keepAlways
        add(other)
        app.activate()
        let alert = app.alerts["Something went wrong"]
        XCTAssertTrue(alert.waitForExistence(timeout: 20))
        snap("22 foqos problem")
        alert.buttons["OK"].tap()
        expect("title", "30 minutes left")
    }
    #endif

    // MARK: Helpers

    private func launch(_ environment: [String: String], isSetUp: Bool = true) {
        app.launchEnvironment = environment
        if isSetUp, !app.launchArguments.contains("-didSetUp") { app.launchArguments += ["-didSetUp", "YES"] }
        app.launch()
    }

    private func say(_ text: String) {
        let field = app.textFields["In your own words"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(text)
        app.buttons["Ask"].tap()
    }

    private func expect(_ id: String, _ text: String, timeout: TimeInterval = 15, line: UInt = #line) {
        let found = app.staticTexts.matching(NSPredicate(format: "identifier == %@ AND label == %@", id, text))
        check(found.firstMatch, id, text, timeout, line)
    }

    private func expectStart(_ id: String, _ text: String, line: UInt = #line) {
        let found = app.staticTexts.matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", id, text))
        check(found.firstMatch, id, text, 15, line)
    }

    private func check(_ element: XCUIElement, _ id: String, _ text: String, _ timeout: TimeInterval, _ line: UInt) {
        guard !element.waitForExistence(timeout: timeout) else { return }
        snap("99 failed")
        XCTFail("Expected \"\(text)\", found \"\(app.staticTexts[id].firstMatch.label)\"", line: line)
    }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
