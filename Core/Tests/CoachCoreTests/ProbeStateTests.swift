import Foundation
import Testing
@testable import CoachCore

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

@Suite struct AppListTests {
    @Test(arguments: [
        "Instagram", " instagram\n", "INSTAGRAM", "com.burbn.instagram", "com.burbn.instagram.AB12CD34EF",
    ])
    func findsPopularApp(text: String) {
        #expect(GatedApp(named: text)?.name == "Instagram")
        #expect(GatedApp(named: text)?.url?.absoluteString == "instagram://")
    }

    @Test func emptyTextIsNoApp() {
        #expect(GatedApp(named: " \n") == nil)
    }

    @Test func anyOtherAppKeepsItsName() {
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

    @Test func appsCanBeAddedOnceAndRemoved() throws {
        var state = ProbeState(now: t0)
        #expect(state.apps.map(\.name) == ["Instagram", "TikTok", "YouTube"])
        state.addApp(try #require(GatedApp(named: "My Game")))
        state.addApp(try #require(GatedApp(named: "my game")))
        #expect(state.apps.count == 4)
        for app in state.apps { state.removeApp(app) }
        #expect(state.apps.isEmpty)
    }

    @Test func appFromShortcutsJoinsTheListAndRemovedAppIsStillGated() throws {
        var state = ProbeState(now: t0)
        _ = state.appOpened("My Game", via: "test", now: t0)
        #expect(state.apps.last?.name == "My Game")
        #expect(state.waitingApp?.name == "My Game")
        state.removeApp(try #require(state.apps.last))
        #expect(state.waitingApp == nil)
        let gated = state.appOpened("My Game", via: "test", now: at(60))
        #expect(gated)
    }
}

@Suite struct SignalTests {
    @Test func unusedPassSignalsAtItsEnd() {
        var state = ProbeState(now: t0)
        #expect(state.signalTime(now: t0) == nil)
        state.startPass(minutes: 2, now: t0)
        #expect(state.signalTime(now: t0) == at(120))
        state.endPass(now: at(5))
        #expect(state.signalTime(now: at(5)) == nil)
    }

    @Test func leavingStopsTheSignalAndComingBackBringsIt() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 2, now: t0)
        _ = state.appOpened("Reddit", via: "test", now: at(1))
        #expect(state.signalTime(now: at(1)) == at(120))
        state.appClosed("Reddit", now: at(30))
        #expect(state.signalTime(now: at(30)) == nil)
        _ = state.appOpened("Reddit", via: "test", now: at(40))
        #expect(state.signalTime(now: at(40)) == at(120))
        // Still inside after the end: the signal must not be taken back.
        #expect(state.signalTime(now: at(125)) == at(120))
    }

    @Test func eachVisitIsItsOwn() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 2, now: t0)
        _ = state.appOpened("Reddit", via: "test", now: at(1))
        let first = state.openVisit("com.reddit.Reddit")
        #expect(first != nil)
        state.appClosed("Reddit", now: at(10))
        #expect(state.openVisit("Reddit") == nil)
        _ = state.appOpened("Reddit", via: "test", now: at(20))
        #expect(state.openVisit("Reddit") != first)
    }
}

@Suite struct GateTests {
    @Test func gateIsClosedWithoutPass() {
        var state = ProbeState(now: t0)
        do { let result = state.appOpened("Instagram", via: "test", now: t0); #expect(result) }
        #expect(state.waitingApp?.name == "Instagram")
        #expect(state.gateCount == 1)
    }

    @Test func unknownOrMissingAppIsStillGated() {
        var state = ProbeState(now: t0)
        do { let result = state.appOpened(nil, via: "test", now: t0); #expect(result) }
        do { let result = state.appOpened("Whatever", via: "test", now: t0); #expect(result) }
        #expect(state.waitingApp?.name == "Whatever")
        #expect(state.log.first?.text.contains("Whatever") == true)
    }

    @Test func runningPassLetsAppThroughAndEndsOnTime() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 2, now: t0)
        do { let result = state.appOpened("Instagram", via: "test", now: t0); #expect(!result) }
        do { let result = state.appOpened("TikTok", via: "test", now: at(119.9)); #expect(!result) }
        #expect(state.gateCount == 0)
        do { let result = state.appOpened("Instagram", via: "test", now: at(120)); #expect(result) }
    }

    @Test func passDoesNotRunBeforeItStarted() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 2, now: t0)
        do { let result = state.appOpened("Instagram", via: "test", now: at(-60)); #expect(result) }
    }

    @Test func endingPassClosesGate() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 2, now: t0)
        state.endPass(now: at(10))
        #expect(state.pass == nil)
        do { let result = state.appOpened("Instagram", via: "test", now: at(11)); #expect(result) }
    }
}

@Suite struct ClosingTests {
    @Test func closingInTime() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 1, now: t0)
        _ = state.appOpened("YouTube", via: "test", now: at(1))
        do { let result = state.appClosed("YouTube", now: at(50)); #expect(result == 0) }
    }

    @Test func stayingPastTheEndIsMeasuredOnce() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 1, now: t0)
        _ = state.appOpened("YouTube", via: "test", now: at(1))
        do { let result = state.appClosed("YouTube", now: at(90)); #expect(result == 30) }
        do { let result = state.appClosed("YouTube", now: at(95)); #expect(result == nil) }
    }

    @Test func closeFiredByOurOwnGateIsNotOverstaying() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 1, now: t0)
        _ = state.appOpened("YouTube", via: "test", now: at(1))
        // The close automation was missed, and the app is opened again later.
        _ = state.appOpened("YouTube", via: "test", now: at(500))
        #expect(state.log.contains { $0.text.contains("never reported") })
        do { let result = state.appClosed("YouTube", now: at(501)); #expect(result == nil) }
    }

    @Test func switchingBetweenGatedAppsKeepsVisitsApart() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 1, now: t0)
        _ = state.appOpened("YouTube", via: "test", now: at(1))
        _ = state.appOpened("TikTok", via: "test", now: at(20))
        do { let result = state.appClosed("YouTube", now: at(20.1)); #expect(result == 0) }
        do { let result = state.appClosed("TikTok", now: at(70)); #expect(result == 10) }
    }

    @Test func laterPassDoesNotHideOverstaying() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 1, now: t0)
        _ = state.appOpened("YouTube", via: "test", now: at(1))
        state.startPass(minutes: 5, now: at(80))
        do { let result = state.appClosed("YouTube", now: at(80)); #expect(result == 20) }
    }
}

@Suite struct FrontTests {
    @Test func countsOncePerGate() {
        var state = ProbeState(now: t0)
        _ = state.appOpened("Instagram", via: "test", now: t0)
        state.cameToFront(now: at(0.5))
        state.cameToFront(now: at(0.6))
        #expect(state.frontCount == 1)
    }

    @Test func openingByHandDoesNotCount() {
        var state = ProbeState(now: t0)
        state.cameToFront(now: t0)
        _ = state.appOpened("Instagram", via: "test", now: t0)
        state.cameToFront(now: at(11))
        #expect(state.frontCount == 0)
        state.cameToFront(now: at(12))
        #expect(state.frontCount == 0)
    }

    @Test func refusedFrontIsNeverCounted() {
        var state = ProbeState(now: t0)
        _ = state.appOpened("Instagram", via: "test", now: t0)
        state.frontRefused("no", now: at(0.1))
        state.cameToFront(now: at(2))
        #expect(state.gateCount == 1)
        #expect(state.frontCount == 0)
    }

    @Test func oneOpeningReportedTwiceCountsOnce() {
        var state = ProbeState(now: t0)
        _ = state.appOpened("Instagram", via: "test", now: t0)
        let second = state.appOpened("Instagram", via: "test", now: at(0.3))
        #expect(second)
        #expect(state.gateCount == 1)
        state.cameToFront(now: at(0.5))
        #expect(state.frontCount == 1)
        _ = state.appOpened("Instagram", via: "test", now: at(0.9))
        #expect(state.gateCount == 1)
    }

    @Test func doubleReportDuringPassKeepsVisit() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 1, now: t0)
        _ = state.appOpened("Instagram", via: "test", now: at(1))
        let second = state.appOpened("Instagram", via: "test", now: at(1.2))
        #expect(!second)
        #expect(!state.log.contains { $0.text.contains("never reported") })
        let over = state.appClosed("Instagram", now: at(90))
        #expect(over == 30)
    }

    @Test func doubleReportAcrossTheEndKeepsVisitAndGate() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 1, now: t0)
        _ = state.appOpened("Instagram", via: "test", now: at(59.8))
        let second = state.appOpened("Instagram", via: "test", now: at(60.2))
        #expect(second)
        let over = state.appClosed("Instagram", now: at(61))
        #expect(over == 1)
    }

    @Test func quickRealOpeningsAreCountedApart() {
        var state = ProbeState(now: t0)
        _ = state.appOpened("Instagram", via: "test", now: t0)
        state.cameToFront(now: at(0.5))
        _ = state.appOpened("Instagram", via: "test", now: at(1.5))
        _ = state.appOpened("TikTok", via: "test", now: at(1.6))
        _ = state.appOpened("TikTok", via: "test", now: at(4))
        #expect(state.gateCount == 4)
        #expect(state.frontCount == 1)
    }

    @Test func passNeedsNoFront() {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 1, now: t0)
        _ = state.appOpened("Instagram", via: "test", now: t0)
        state.cameToFront(now: at(1))
        #expect(state.frontCount == 0)
    }

    @Test func resetClearsCountsButKeepsPass() {
        var state = ProbeState(now: t0)
        _ = state.appOpened("Instagram", via: "test", now: t0)
        state.startPass(minutes: 1, now: t0)
        state.resetCounts(now: t0)
        state.cameToFront(now: at(1))
        #expect(state.gateCount == 0)
        #expect(state.frontCount == 0)
        #expect(state.pass != nil)
    }
}

@Suite struct SavingTests {
    /// Saved by the version that is already on the phone.
    @Test func dataFromVersion01IsKept() throws {
        let json = #"""
        {"createdAt":821692800,"gateCount":1,"visits":{"Instagram":{"passEnd":821692860}},"lastOpening":{"date":821692900,"app":"TikTok"},"frontCount":0,"frontRequestedAt":821692900,"waitingApp":"TikTok","pass":{"end":821692860,"start":821692800},"log":[{"id":"DBD33BA3-9EB3-45DD-BB95-2FC5C082F747","text":"TikTok opened, no pass, gate closed (direct)","date":821692900},{"id":"D8CCB1FC-DC9E-4A94-B8F3-F6EBFB09FC4C","text":"Instagram opened, pass running, stayed out of the way (direct)","date":821692801},{"id":"C893624D-AF6F-4469-BBE8-F28AE083D61F","text":"Pass started, 1 min","date":821692800}]}
        """#
        var state = try JSONDecoder().decode(ProbeState.self, from: Data(json.utf8))
        #expect(state.createdAt == t0)
        #expect(state.gateCount == 1)
        #expect(!state.log.isEmpty)
        #expect(state.apps.count == 3)
        let over = state.appClosed("Instagram", now: at(70))
        #expect(over == 10)
    }

    @Test func survivesSaving() throws {
        var state = ProbeState(now: t0)
        state.startPass(minutes: 2, now: t0)
        _ = state.appOpened("Instagram", via: "test", now: at(1))
        var copy = try JSONDecoder().decode(ProbeState.self, from: JSONEncoder().encode(state))
        #expect(copy == state)
        do { let result = copy.appClosed("Instagram", now: at(130)); #expect(result == 10) }
    }

    @Test func logIsLimitedAndNewestFirst() {
        var state = ProbeState(now: t0)
        for i in 0..<(ProbeState.logLimit + 5) { state.note("\(i)", now: at(Double(i))) }
        #expect(state.log.count == ProbeState.logLimit)
        #expect(state.log.first?.text == "\(ProbeState.logLimit + 4)")
    }
}
