import Foundation
import Testing
@testable import CoachCore

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

@Suite struct GatedAppTests {
    @Test(arguments: ["Instagram", " instagram\n", "INSTAGRAM", "com.burbn.instagram"])
    func findsApp(text: String) {
        #expect(GatedApp(shortcutText: text) == .instagram)
    }

    @Test(arguments: [nil, "", "  ", "Safari", "Instagram Lite"] as [String?])
    func rejectsOthers(text: String?) {
        #expect(GatedApp(shortcutText: text) == nil)
    }

    @Test func everyAppIsFoundByNameAndBundleID() {
        for app in GatedApp.allCases {
            #expect(GatedApp(shortcutText: app.rawValue) == app)
            #expect(GatedApp(shortcutText: app.bundleID) == app)
        }
    }
}

@Suite struct GateTests {
    @Test func gateIsClosedWithoutPass() {
        var state = ProbeState(now: t0)
        do { let result = state.appOpened("Instagram", via: "test", now: t0); #expect(result) }
        #expect(state.waitingApp == .instagram)
        #expect(state.gateCount == 1)
    }

    @Test func unknownOrMissingAppIsStillGated() {
        var state = ProbeState(now: t0)
        do { let result = state.appOpened(nil, via: "test", now: t0); #expect(result) }
        do { let result = state.appOpened("Whatever", via: "test", now: t0); #expect(result) }
        #expect(state.waitingApp == nil)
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
