import Foundation
import Testing
@testable import CoachCore

/// Seconds after noon.
private func s(_ seconds: Double) -> Moment { at(10, 12, 0, seconds) }

@Suite struct AutomationTests {
    @Test func gateIsClosedForAnyAppWithoutPass() {
        var state = newState()
        for text in ["Instagram", "Whatever", nil] as [String?] {
            let closed = state.appOpened(text, via: "test", now: s(0))
            #expect(closed)
        }
        #expect(state.gateCount == 3)
        #expect(state.waitingApp == nil)
        #expect(state.hasSeenOpening)
        #expect(state.apps.last?.name == "Whatever")
    }

    @Test func runningPassLetsAppsThroughAndEndsOnTime() {
        var state = newState()
        state.startPass(for: instagram, minutes: 2, now: s(0))
        let first = state.appOpened("Instagram", via: "test", now: s(1))
        let last = state.appOpened("com.burbn.instagram", via: "test", now: s(119.9))
        let late = state.appOpened("Instagram", via: "test", now: s(121))
        #expect(!first)
        #expect(!last)
        #expect(late)
        #expect(state.gateCount == 1)
    }

    @Test func lateLeavingIsMeasuredOnce() {
        var state = newState()
        state.startPass(for: instagram, minutes: 1, now: s(0))
        _ = state.appOpened("Instagram", via: "test", now: s(1))
        let over = state.appClosed("Instagram", now: s(90))
        let again = state.appClosed("Instagram", now: s(95))
        #expect(over == 30)
        #expect(again == nil)
    }

    /// Seen on a real iPhone: the closing automation also ran at every opening,
    /// and an emergency pass then ended without an alarm.
    @Test func closingReportedAtOpeningKeepsTheSignal() {
        var state = newState()
        state.startPass(for: instagram, minutes: 5, isEmergency: true, now: s(0))
        _ = state.appOpened("Instagram", via: "test", now: s(0.3))
        let over = state.appClosed("Instagram", now: s(0.6))
        #expect(over == nil)
        #expect(!state.hasSeenClosing)
        #expect(state.openVisit("Instagram") != nil, "the guard still has something to guard")
        #expect(state.signalTime(now: s(1).date) == s(300).date)
        #expect(state.signalTime(now: s(302).date) == s(300).date)
        let late = state.appClosed("Instagram", now: s(310))
        #expect(late == 10)
        #expect(state.signalTime(now: s(311).date) == nil)
    }

    @Test func missedClosingIsNotOverstaying() {
        var state = newState()
        state.startPass(for: instagram, minutes: 1, now: s(0))
        _ = state.appOpened("Instagram", via: "test", now: s(1))
        _ = state.appOpened("Instagram", via: "test", now: s(500))
        let over = state.appClosed("Instagram", now: s(501))
        #expect(over == nil)
        #expect(state.isTodayKept)
        #expect(state.log.contains { $0.text.contains("never reported") })
    }

    @Test func visitsToTwoAppsAreKeptApart() {
        var state = newState()
        state.startPass(for: instagram, minutes: 1, now: s(0))
        _ = state.appOpened("Instagram", via: "test", now: s(1))
        _ = state.appOpened("TikTok", via: "test", now: s(20))
        let first = state.appClosed("Instagram", now: s(20.1))
        let second = state.appClosed("TikTok", now: s(70))
        #expect(first == 0)
        #expect(second == 10)
    }

    @Test func oneOpeningReportedTwiceCountsOnce() {
        var state = newState()
        _ = state.appOpened("Instagram", via: "test", now: s(0))
        let second = state.appOpened("Instagram", via: "test", now: s(0.3))
        state.cameToFront(now: s(0.5))
        _ = state.appOpened("Instagram", via: "test", now: s(0.9))
        #expect(second)
        #expect(state.gateCount == 1)
        #expect(state.frontCount == 1)
    }

    @Test func doubleReportDuringPassKeepsVisit() {
        var state = newState()
        state.startPass(for: instagram, minutes: 1, now: s(0))
        _ = state.appOpened("Instagram", via: "test", now: s(59.8))
        _ = state.appOpened("Instagram", via: "test", now: s(60.2))
        let over = state.appClosed("Instagram", now: s(61))
        #expect(over == 1)
    }

    @Test func frontIsOnlyCountedWhenItWasOurDoing() {
        var state = newState()
        _ = state.appOpened("Instagram", via: "test", now: s(0))
        state.cameToFront(now: s(4))
        _ = state.appOpened("Instagram", via: "test", now: s(10))
        state.frontRefused("no", now: s(10.1).date)
        state.cameToFront(now: s(11))
        #expect(state.gateCount == 2)
        #expect(state.frontCount == 0)
        state.resetCounts(now: s(12).date)
        #expect(state.gateCount == 0)
    }

    @Test func emptyAppListStillGates() {
        var state = newState()
        for app in state.apps { state.removeApp(app) }
        #expect(state.apps.isEmpty)
        let closed = state.appOpened("Instagram", via: "test", now: s(0))
        #expect(closed)
        #expect(state.apps == [instagram])
    }
}

@Suite struct SignalTests {
    @Test func followsTheVisit() {
        var state = newState()
        #expect(state.signalTime(now: s(0).date) == nil)
        state.startPass(for: reddit, minutes: 2, now: s(0))
        #expect(state.signalTime(now: s(0).date) == s(120).date)
        _ = state.appOpened("Reddit", via: "test", now: s(1))
        state.appClosed("Reddit", now: s(30))
        #expect(state.signalTime(now: s(30).date) == nil)
        _ = state.appOpened("Reddit", via: "test", now: s(40))
        #expect(state.signalTime(now: s(40).date) == s(120).date)
        #expect(state.signalTime(now: s(125).date) == s(120).date, "still inside, so it must not be taken back")
    }

    @Test func comingToOurAppInTimeEndsTheVisit() {
        var state = newState()
        state.startPass(for: reddit, minutes: 2, now: s(0))
        _ = state.appOpened("Reddit", via: "test", now: s(1))
        state.cameToFront(now: s(60))
        #expect(state.signalTime(now: s(60).date) == nil)
        #expect(state.openVisit("Reddit") == nil)
    }

    @Test func comingToOurAppLateLeavesTheMeasuringToTheClosing() {
        var state = newState()
        state.startPass(for: reddit, minutes: 1, now: s(0))
        _ = state.appOpened("Reddit", via: "test", now: s(1))
        state.cameToFront(now: s(150))
        let over = state.appClosed("Reddit", now: s(150.2))
        #expect(over == 90.2 || abs((over ?? 0) - 90.2) < 0.001)
        #expect(!state.isTodayKept)
    }

    @Test func newPassIsSignalledEvenIfAnOldClosingNeverCame() {
        var state = newState()
        state.startPass(for: reddit, minutes: 1, now: s(0))
        _ = state.appOpened("Reddit", via: "test", now: s(1))
        state.startPass(for: instagram, minutes: 2, now: s(1000))
        #expect(state.signalTime(now: s(1000).date) == s(1120).date)
    }

    @Test func finishingEarlyTakesTheSignalBack() {
        var state = newState()
        state.startPass(for: reddit, minutes: 2, now: s(0))
        state.finishPass(now: s(10).date)
        #expect(state.signalTime(now: s(10).date) == nil)
    }
}

@Suite struct LockTests {
    @Test func grantWorksOnceAndOnlyWhileFresh() {
        var state = newState()
        state.setGrant(reddit, minutes: 4, isEmergency: false, now: s(0).date)
        let first = state.takeGrant(now: s(5).date)
        let second = state.takeGrant(now: s(6).date)
        #expect(first?.minutes == 4)
        #expect(second == nil)
        state.setGrant(reddit, minutes: 4, isEmergency: false, now: s(0).date)
        let old = state.takeGrant(now: s(121).date)
        #expect(old == nil)
        #expect(state.grant == nil)
    }

    @Test func lockAtTheEndMeansNobodyOverstayed() {
        var state = newState()
        state.setUnlocked(true, now: s(0).date)
        state.startPass(for: reddit, minutes: 1, now: s(0))
        _ = state.appOpened("Reddit", via: "test", now: s(1))
        state.lockedAtEnd(now: s(61).date)
        let over = state.appClosed("Reddit", now: s(600))
        #expect(over == nil)
        #expect(!state.isUnlocked)
        #expect(state.isTodayKept)
        #expect(state.signalTime(now: s(61).date) == nil)
    }
}

@Suite struct AppListTests {
    @Test(arguments: [
        "Instagram", " instagram\n", "INSTAGRAM", "com.burbn.instagram", "com.burbn.instagram.AB12CD34EF",
    ])
    func findsPopularApp(text: String) {
        #expect(GatedApp(named: text) == instagram)
        #expect(GatedApp(named: text)?.url?.absoluteString == "instagram://")
    }

    @Test func emptyTextIsNoAppAndOthersKeepTheirName() {
        #expect(GatedApp(named: " \n") == nil)
        #expect(GatedApp(named: "Instagram Lite")?.name == "Instagram Lite")
        #expect(GatedApp(named: "My Game")?.url == nil)
    }

    @Test func popularAppsAreDistinctAndHaveLinks() {
        #expect(Set(GatedApp.popular.map(\.id)).count == GatedApp.popular.count)
        for app in GatedApp.popular {
            #expect(app.url != nil)
            #expect(app.bundleID.flatMap { GatedApp(named: $0) } == app)
        }
    }

    @Test func appsAreAddedOnce() {
        var state = newState()
        state.addApp(GatedApp(named: "My Game")!)
        state.addApp(GatedApp(named: "my game")!)
        #expect(state.apps.count == 4)
    }
}

@Suite struct SavingTests {
    @Test func survivesSaving() throws {
        var state = newState()
        state.plant(goal: 7, now: s(0))
        state.remember(CheckInRecord(date: s(0).date, app: "Reddit", reasons: ["a"], decision: .allowed, minutes: 1), now: s(0))
        state.startPass(for: reddit, minutes: 1, now: s(0))
        _ = state.appOpened("Reddit", via: "test", now: s(1))
        state.setGrant(reddit, minutes: 1, isEmergency: true, now: s(2).date)
        var copy = try JSONDecoder().decode(CoachState.self, from: JSONEncoder().encode(state))
        #expect(copy == state)
        let over = copy.appClosed("Reddit", now: s(70))
        #expect(over == 10)
    }

    @Test func logIsLimitedAndNewestFirst() {
        var state = newState()
        for i in 0..<(CoachState.logLimit + 5) { state.note("\(i)", now: s(Double(i)).date) }
        #expect(state.log.count == CoachState.logLimit)
        #expect(state.log.first?.text == "\(CoachState.logLimit + 4)")
    }
}
