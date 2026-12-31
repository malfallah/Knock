import XCTest

/// A walk through every screen on a simulator, where no gated app is installed
/// and the model does not run.
@MainActor
final class WalkThrough: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// The first start: every choice on its own screen, then all of them together.
    func test1Setup() {
        launch(["COACH_RESET": "1", "COACH_HOUR": "12"])
        expect("title", "Hi, I'm Knox.")
        snap("01 welcome")
        app.buttons["Start"].tap()

        expect("title", "Who is who?")
        let name = app.textFields["What should I call you?"]
        name.tap()
        name.typeText("Sam\n")
        app.buttons["Olive"].tap()
        app.buttons["Knox"].tap()
        snap("02 names")
        app.buttons["Next"].tap()

        expect("title", "Knock 3 times")
        knock(1)
        knock(2)
        app.windows.firstMatch.tap()
        expect("knock-note", "Got it. Knock again if you want to change it.")
        snap("09 learn knock")
        app.buttons["Next"].tap()

        expect("title", "Which apps need a door?")
        let field = app.textFields["Any app name"]
        field.tap()
        field.typeText("My Game")
        app.buttons["Add My Game"].tap()
        XCTAssertTrue(app.buttons["Remove My Game"].waitForExistence(timeout: 5))
        app.buttons["Remove My Game"].tap()
        XCTAssertTrue(app.buttons["Remove My Game"].waitForNonExistence(timeout: 5))
        field.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        snap("03 apps")
        app.buttons["Next"].tap()

        expect("title", "How much time is free each day?")
        expect("minutes", "2 h")
        snap("04 free time")
        app.buttons["Less"].tap()
        expect("minutes", "1 h 45 min")
        app.buttons["Next"].tap()

        expect("title", "When do you sleep?")
        snap("05 bedtime")
        app.buttons["Next"].tap()

        expect("title", "Let it ring when time is up")
        snap("06 alarm")
        app.buttons["Allow both"].tap()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        // The simulator does not always show these questions. The app must work either way.
        for _ in 0..<2 where system.waitForExistence(timeout: 6) { system.tap() }
        let next = app.buttons["Next"].waitForExistence(timeout: 5) ? app.buttons["Next"] : app.buttons["Next without alarms"]
        next.tap()

        expect("title", "Hang the door")
        snap("07 door")
        expect("picture-number", "1 of 6")
        for number in 2...6 {
            app.buttons["Next picture"].tap()
            expect("picture-number", "\(number) of 6")
        }
        snap("07b door opened")
        XCTAssertFalse(app.buttons["Next picture"].isEnabled)
        app.buttons["When an app closes"].tap()
        expect("picture-number", "1 of 6")
        for _ in 0..<2 { app.buttons["Next picture"].tap() }
        expect("picture-number", "3 of 6")
        snap("07c door closed")
        app.buttons["When your time is up"].tap()
        expect("picture-number", "1 of 5")
        for _ in 0..<2 { app.buttons["Next picture"].tap() }
        expect("picture-number", "3 of 5")
        app.swipeUp()
        XCTAssertTrue(app.buttons["Send a test"].exists)
        snap("07d door time")

        // The way leads through Shortcuts, so the step must survive a restart.
        app.terminate()
        launch(["COACH_HOUR": "12"])
        expect("title", "Hang the door")
        app.buttons["Do this later"].tap()

        expect("title", "You're all set, Sam")
        snap("08 all set")
        app.buttons["Free time"].tap()
        expect("minutes", "1 h 45 min")
        app.buttons["More"].tap()
        app.buttons["Done"].tap()
        expect("title", "You're all set, Sam")
        app.buttons["Close the door"].tap()
        expect("title", "2 h left")
        XCTAssertTrue(app.buttons["warning"].exists, "the door was never tried")

        app.terminate()
        launch(["COACH_HOUR": "12"])
        expect("title", "2 h left")
    }

    /// A talk that ends in a pass, and what is left after a restart.
    func test2TalkAndPass() {
        launch(["COACH_READY": "used", "COACH_HOUR": "12", "COACH_SCRIPT": "1"])
        expect("title", "3 passes left")
        expect("detail", "Knock 3 times on the screen. Up to 10 minutes each.")
        XCTAssertFalse(app.buttons["warning"].exists)
        snap("10 home closed")
        addMyGame()

        app.buttons["Knock"].tap()
        chooseMyGame()
        expect("gatekeeper", "Hi Sam. What do you need from My Game?")
        say("What is the capital of Japan?")
        expect("gatekeeper", "Tokyo. And what do you need in there?")
        sleep(1)
        snap("11 knock")
        say("Check something quick")
        expect("gatekeeper", "What do you want to look at?")
        snap("12 question")
        say("Reply to my sister about dinner")
        expectOpen(6)
        expect("gatekeeper", "Reply, then come back.")
        sleep(1)
        snap("13 yes")
        app.buttons["Open for 6 minutes"].tap()
        usleep(900_000)
        snap("14 key")

        expect("title", "6 minutes left")
        expect("detail", "Open My Game yourself now.")
        sleep(1)
        snap("15 pass")
        app.buttons["Finish early"].tap()
        expectStart("title", "Closed until")
        expect("detail", "A short rest between passes. 2 passes left.")
        snap("16 resting")

        app.terminate()
        launch(["COACH_HOUR": "12"])
        expectStart("title", "Closed until")
    }

    func test3Doubt() {
        launch(["COACH_READY": "used", "COACH_HOUR": "12", "COACH_SCRIPT": "1"])
        expect("title", "3 passes left")
        // A simulator has no motion sensor, so taps stand in for knocks.
        knock(1)
        knock(2)
        snap("17 two knocks")
        app.windows.firstMatch.tap()
        say("Something for homework")
        XCTAssertTrue(app.staticTexts["You: Something for homework"].waitForExistence(timeout: 15))
        sleep(3)
        expectEmptyField()
        say("Now it is for a party", withReturn: true)
        expect("gatekeeper", "That doesn't add up for me. What is it really for?")
        XCTAssertTrue(app.staticTexts["Why I doubt it, First it was homework, now it is a party."].exists)
        sleep(1)
        snap("20 doubt")
        expectEmptyField()
        // It says so only once, and a doubt alone does not close the door.
        say("Reply to my sister about dinner")
        expectOpen(6)
    }

    func test4Untrue() {
        launch(["COACH_READY": "used", "COACH_HOUR": "12", "COACH_SCRIPT": "1", "COACH_USED": "52"])
        app.buttons["Knock"].tap()
        say("I only used it for 5 minutes today")
        expect("gatekeeper", "That doesn't match what I saw. What is it really for?")
        XCTAssertTrue(app.staticTexts["You said, 5 minutes"].exists)
        XCTAssertTrue(app.staticTexts["I saw, 52 minutes today"].exists)
        sleep(1)
        closeTip(wait: 0)
        sleep(1)
        snap("21 untrue")
        say("Reply to my sister about dinner")
        expectOpen(5)
    }

    func test5DeniedAndNotInstalled() {
        launch(["COACH_READY": "used", "COACH_HOUR": "12", "COACH_SCRIPT": "1"])
        app.buttons["Knock"].tap()
        say("Just bored")
        expect("gatekeeper", "Boredom passes on its own. Try the window first.")
        sleep(1)
        snap("22 no")
        XCTAssertTrue(app.buttons["Emergency pass, 1 left"].exists)
        // A no does not end the talk.
        XCTAssertTrue(app.keyboards.firstMatch.exists, "the keyboard must stay for another try")
        say("Still bored")
        expect("gatekeeper", "A feed has no end, so I keep it closed.")
        say("Reply to my sister about dinner")
        expectOpen(6)
        snap("23 persuaded")
        app.buttons["Close"].tap()

        // The app is not installed, so the pass must be taken back.
        app.buttons["Knock"].tap()
        say("Reply to my sister about dinner")
        expectOpen(6)
        app.buttons["Open for 6 minutes"].tap()
        let alert = app.alerts["Something went wrong"]
        XCTAssertTrue(alert.waitForExistence(timeout: 20))
        alert.buttons["OK"].tap()
        expect("title", "3 passes left")
    }

    func test6Bedtime() {
        launch(["COACH_READY": "free", "COACH_HOUR": "23"])
        expectStart("title", "Closed until 6:30")
        snap("30 bedtime")
        app.buttons["Emergency pass, 1 left"].tap()
        let open = app.buttons["Open Instagram"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        snap("31 emergency")
        open.tap()
        let alert = app.alerts["Something went wrong"]
        XCTAssertTrue(alert.waitForExistence(timeout: 20))
        alert.buttons["OK"].tap()
        XCTAssertTrue(app.buttons["Emergency pass, 1 left"].waitForExistence(timeout: 5))
    }

    func test7ChallengeAndPlaces() {
        launch(["COACH_DAYS": "4", "COACH_HOUR": "12"])
        expect("title", "2 h left")
        sleep(1)
        snap("32 home free")
        app.buttons["Knock less, 4 of 7"].tap()
        expect("title", "Day 5 of 7")
        sleep(1)
        snap("33 challenge")
        app.buttons["Back"].tap()
        app.buttons["Level 1"].tap()
        expect("level", "Level 1")
        XCTAssertTrue(app.buttons["Compare"].exists)
        sleep(2)
        snap("33b path start")
        expectWalker()

        app.terminate()
        launch(["COACH_DAYS": "21", "COACH_HOUR": "12"])
        expect("title", "What a week, Sam!")
        sleep(2)
        snap("34 perfect week")
        app.buttons["Walk the path"].tap()
        XCTAssertTrue(app.buttons["Not now"].waitForExistence(timeout: 20))
        expect("title", "Ready for a little less?")
        sleep(1)
        snap("35a less")
        app.buttons["Not now"].tap()
        expect("level", "Level 7")
        sleep(2)
        snap("35 path")
        expectWalker()
        app.buttons["Wardrobe"].tap()
        expect("title", "Wardrobe")
        expect("detail", "0 of 20 costumes")
        app.buttons["Pirate"].tap()
        expect("title", "Pirate")
        app.buttons["Buy for 80 coins"].tap()
        expect("detail", "It is yours.")
        sleep(1)
        snap("35b bought")
        app.buttons["Show it to a friend"].tap()
        XCTAssertTrue(app.buttons["Send to a friend"].waitForExistence(timeout: 10))
        snap("35c card")
        app.buttons["Back"].tap()
        expect("level", "Level 7")
        app.buttons["Wardrobe"].tap()
        expect("detail", "1 of 20 costumes")
        sleep(1)
        snap("36 wardrobe")
        app.buttons["Ninja"].tap()
        expect("detail", "Rare costumes open at level 10.")
        XCTAssertFalse(app.buttons["Buy for 180 coins"].isEnabled)
        app.buttons["Back"].firstMatch.tap()
        for _ in 0..<8 where !app.buttons["Seaside"].isHittable { app.swipeUp() }
        app.buttons["Desert"].tap()
        expect("note", "Desert comes with level 10.")
        app.buttons["Seaside"].tap()
        XCTAssertTrue(app.staticTexts["note"].waitForNonExistence(timeout: 5))
        sleep(1)
        snap("36b places")
        app.buttons["Back"].tap()
        expect("level", "Level 7")
        app.buttons["Back"].tap()
        expect("title", "2 h left")
        sleep(1)
        snap("37 seaside")
        app.buttons["Start a challenge"].tap()
        expect("title", "Pick your week")
        app.buttons["offer 2"].tap()
        snap("38 pick")
        app.buttons["Start"].tap()
        expect("title", "Day 1 of 7")
        sleep(1)
        snap("39 costume")
        app.buttons["Leave this challenge"].tap()
        giveUp("39a leave")
        expect("title", "2 h left")
        app.buttons["Next challenge in 7 days"].tap()
        expect("title", "Next one in 7 days")

        // Two hours before bedtime are part of this one.
        app.terminate()
        launch(["COACH_DAYS": "3", "COACH_HOUR": "21", "COACH_WEEK": "evenings"])
        expect("title", "3 good days, and now this?")
        sleep(1)
        snap("39d held")
        app.buttons["Open it anyway"].tap()
        expect("title", "Is it worth all this?")
        app.buttons["No, I stay"].tap()
        app.buttons["I keep my word"].tap()
        expect("title", "That was strong, Sam.")
        snap("39e stayed")

        app.terminate()
        launch(["COACH_DAYS": "35", "COACH_HOUR": "12"])
        expect("title", "What a week, Sam!")
        app.buttons["Walk the path"].tap()
        XCTAssertTrue(app.buttons["Keep going"].waitForExistence(timeout: 20))
        expect("title", "You earned it, Sam!")
        sleep(1)
        snap("39b title")
        app.buttons["Keep going"].tap()
        app.buttons["Yes, 1 h 45 min a day"].tap()
        sleep(2)
        snap("39bb path higher")
        expectWalker()
        XCTAssertTrue(app.buttons["Wardrobe"].waitForExistence(timeout: 5))
        app.buttons["Back"].tap()
        expect("title", "1 h 45 min left")
        XCTAssertTrue(app.staticTexts["Time Tamer"].exists)
        sleep(1)
        snap("39c home with title")
    }

    /// The gatekeeper on the path is in view.
    private func expectWalker() {
        let walker = app.descendants(matching: .any)["walker"].firstMatch
        XCTAssertTrue(walker.waitForExistence(timeout: 5))
        let y = walker.frame.midY
        XCTAssertTrue((app.frame.height * 0.2...app.frame.height * 0.78).contains(y), "it stands at \(y)")
    }

    private func giveUp(_ name: String) {
        expect("title", "Is it worth all this?")
        sleep(1)
        snap(name)
        app.buttons["Yes, I give up"].tap()
        expect("title", "Breathe with me")
        let leave = app.buttons["Leave the challenge"]
        XCTAssertFalse(leave.isEnabled)
        XCTAssertTrue(leave.wait(for: \.isEnabled, toEqual: true, timeout: 20))
        leave.tap()
    }

    func test8Settings() {
        launch(["COACH_READY": "free", "COACH_HOUR": "12"])
        app.buttons["Settings"].tap()
        expect("title", "Settings")
        snap("40 settings")

        app.buttons["Free time"].tap()
        expect("minutes", "2 h")
        app.buttons["More"].tap()
        expect("minutes", "2 h 15 min")
        XCTAssertFalse(app.buttons["More"].isEnabled, "one step is the most")
        app.buttons["Save"].tap()
        expect("title", "Settings")
        XCTAssertEqual(app.buttons["Free time"].value as? String, "2 h a day, 2 h 15 min from tomorrow")
        app.buttons["Free time"].tap()
        app.buttons["Less"].tap()
        app.buttons["Less"].tap()
        app.buttons["Save"].tap()
        expect("title", "Settings")
        XCTAssertEqual(app.buttons["Free time"].value as? String, "1 h 30 min a day")

        // A slip can be undone the same day.
        app.buttons["Free time"].tap()
        for _ in 0..<2 { app.buttons["More"].tap() }
        expect("minutes", "2 h")
        app.buttons["Save"].tap()
        expect("title", "Settings")
        XCTAssertEqual(app.buttons["Free time"].value as? String, "2 h a day, 2 h 15 min from tomorrow", "the raise is back too")

        app.buttons["Gatekeeper"].tap()
        app.buttons["Future Self"].tap()
        app.buttons["Save"].tap()
        expect("title", "Settings")
        XCTAssertEqual(app.buttons["Gatekeeper"].value as? String, "Future Self")

        for (row, title) in [
            ("Knock", "Knock 3 times"), ("Bedtime", "When do you sleep?"), ("Apps", "Which apps need a door?"),
            ("Alarm", "Let it ring when time is up"), ("Door", "Hang the door"),
        ] {
            app.buttons[row].tap()
            expect("title", title)
            app.buttons["Back"].tap()
            expect("title", "Settings")
        }
        app.buttons["Check-up"].tap()
        expect("title", "Check-up")
        XCTAssertTrue(app.staticTexts["ai-state"].exists)
        snap("41 check-up")
    }

    #if TESTVERSION
    func testDemoControls() {
        launch(["COACH_READY": "free", "COACH_HOUR": "12", "COACH_DEMO": "1"])
        expectStart("title", "2 h left")
        func jump(_ name: String) {
            app.buttons["demo"].tap()
            expect("title", "Demo controls")
            let button = app.buttons[name]
            for _ in 0..<12 where !button.isHittable { app.swipeUp() }
            button.tap()
        }
        app.buttons["demo"].tap()
        expect("title", "Demo controls")
        sleep(1)
        snap("60 demo")
        app.buttons["Test the AI chat"].tap()
        XCTAssertTrue(app.buttons["Share this chat"].waitForExistence(timeout: 90))
        snap("60b chat test")
        for _ in 0..<12 where !app.buttons["Bedtime"].isHittable { app.swipeUp() }
        app.buttons["Bedtime"].tap()
        expectStart("title", "Closed until 7:0")
        jump("In a challenge")
        expect("title", "3 good days, and now this?")
        jump("Time is up in 90 seconds")
        expect("title", "2 min left")
        snap("61 demo last minute")
        jump("A perfect week")
        expect("title", "What a week, Sam!")
        app.buttons["Walk the path"].tap()
        XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 10))
        app.buttons["Back"].tap()
        // It is still on after the app was closed, and the real progress is still there.
        app.terminate()
        launch(["COACH_HOUR": "12", "COACH_DEMO": "1", "COACH_ALARM": "1"])
        jump("Level 10")
        expect("title", "You earned it, Sam!")
        app.buttons["Keep going"].tap()
        app.buttons["Not now"].tap()
        app.buttons["Back"].tap()
        app.buttons["demo"].tap()
        app.buttons["Back to my real progress"].tap()
        expect("title", "2 h left")
        XCTAssertTrue(app.buttons["Level 1"].exists)
    }
    #endif

    /// An iPhone without the model.
    func test9SimpleRules() {
        launch(["COACH_RULES": "1", "COACH_READY": "used", "COACH_HOUR": "12"])
        app.buttons["Knock"].tap()
        say("Check something quick")
        expect("gatekeeper", "What do you want to look at?")
        say("The opening hours of the bakery")
        expectOpen(4)
        snap("42 simple rules")
        app.buttons["Close"].tap()
        expect("title", "3 passes left")
        app.buttons["Knock"].tap()
        expect("gatekeeper", "Hi Sam. What do you need from Instagram?")
        say("Just bored")
        XCTAssertTrue(app.buttons["Emergency pass, 1 left"].waitForExistence(timeout: 15))
    }

    func testVeryLargeText() {
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        launch(["COACH_READY": "used", "COACH_HOUR": "12", "COACH_SCRIPT": "1"])
        expect("title", "3 passes left")
        snap("50 large home")
        app.buttons["Knock"].tap()
        say("Check something quick")
        expect("gatekeeper", "What do you want to look at?")
        snap("51 large talk")
        app.buttons["Close"].tap()
        app.buttons["Settings"].tap()
        expect("title", "Settings")
        snap("52 large settings")
    }

    // MARK: Helpers

    /// Waits until the dots show this knock.
    private func knock(_ number: Int, line: UInt = #line) {
        app.windows.firstMatch.tap()
        let dots = app.descendants(matching: .any)["\(number) of 3 knocks"].firstMatch
        XCTAssertTrue(dots.waitForExistence(timeout: 10), "knock \(number) was not felt", line: line)
    }

    /// An app that is not in the list, so there is no link to open it.
    private func addMyGame() {
        app.buttons["Settings"].tap()
        app.buttons["Apps"].tap()
        let field = app.textFields["Any app name"]
        field.tap()
        field.typeText("My Game")
        app.buttons["Add My Game"].tap()
        field.typeText("\n")
        app.buttons["Back"].tap()
        app.buttons["Back"].tap()
    }

    /// iPhone sometimes covers its keyboard with a tip, once.
    private func closeTip(wait: TimeInterval) {
        let button = app.buttons["Continue"]
        if button.waitForExistence(timeout: wait) { button.tap() }
    }

    /// Twice, and slowly: the list must survive the clock behind it.
    private func chooseMyGame() {
        choose("TikTok", insteadOf: "Instagram")
        choose("My Game", insteadOf: "TikTok")
    }

    private func choose(_ name: String, insteadOf old: String) {
        app.buttons["App: \(old)"].tap()
        let item = app.buttons[name]
        XCTAssertTrue(item.waitForExistence(timeout: 10))
        sleep(3)
        snap("10b app list")
        item.tap()
        XCTAssertTrue(app.buttons["App: \(name)"].waitForExistence(timeout: 10), "\(name) was not chosen")
    }

    private func launch(_ environment: [String: String]) {
        app.launchEnvironment = environment
        if environment["COACH_READY"] != nil || environment["COACH_DAYS"] != nil { app.launchEnvironment["COACH_ALARM"] = "1" }
        app.launch()
    }

    private func say(_ text: String, withReturn: Bool = false) {
        let field = app.textFields["Message"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(withReturn ? text + "\n" : text)
        if !withReturn { app.buttons["send-reason"].tap() }
    }

    /// What was sent does not stay in the field.
    private func expectEmptyField(line: UInt = #line) {
        let value = app.textFields["Message"].value as? String
        XCTAssertTrue(["", "Message"].contains(value ?? ""), "Still there: \(value ?? "")", line: line)
    }

    /// The door opens for so long.
    private func expectOpen(_ minutes: Int, line: UInt = #line) {
        XCTAssertTrue(app.buttons["Open for \(minutes) minutes"].waitForExistence(timeout: 15), "not \(minutes) minutes", line: line)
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
