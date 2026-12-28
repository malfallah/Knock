import Foundation
import Testing
@testable import CoachCore

/// Data as an earlier build of version 2 saved it. New fields must not break it.
private let savedBefore = #"""
{"isSetUp": true, "celebrated": 0, "frontCount": 0, "grove": [], "today": {"hadLateLeave": false, "passes": [], "checkIns": [], "number": 20828, "freeUsed": 0, "uses": {}, "stayedPastFree": false}, "hasSeenOpening": false, "gateCount": 0, "createdAt": 821293200, "settings": {"userName": "Sam", "keeperName": "Knox", "freeMinutes": 60, "night": {"end": 390, "start": 1350}, "hasSounds": true}, "hasSeenClosing": false, "isClosingWrong": false, "apps": [{"name": "Instagram", "bundleID": "com.burbn.instagram", "link": "instagram"}, {"name": "TikTok", "bundleID": "com.zhiliaoapp.musically", "link": "snssdk1233"}, {"name": "YouTube", "bundleID": "com.google.ios.youtube", "link": "youtube"}], "visits": {}, "log": [{"text": "Setup finished", "date": 821293200, "id": "41DE47B5-6FD3-424B-B0C0-13DA91DDD3B8"}]}
"""#

@Suite struct SecondReviewTests {
    @Test func dataSavedBeforeStaysReadable() throws {
        let state = try JSONDecoder().decode(CoachState.self, from: Data(savedBefore.utf8))
        #expect(state.isSetUp)
        #expect(state.settings.freeMinutes == 60)
        #expect(state.settings.userName == "Sam")
        #expect(CoachState(firstVersion: Data(savedBefore.utf8), now: at(10, 12)) == nil, "it is not the first version")
    }

    @Test func freeTimeEndsEvenIfTheGuardDiedOnTheLockedPhone() throws {
        var state = freshState()
        state.plant(goal: 7, now: at(10, 12))
        _ = state.appOpened("Instagram", via: "test", now: at(10, 12))
        state.phoneLocked("Instagram", now: at(10, 12, 10).date)
        state.guardStopped("Instagram", isPhoneLocked: true, now: at(10, 12, 20))
        #expect(state.signalTime(now: at(10, 13).date) == at(10, 15, 10).date)
        #expect(state.freeLeft(at: at(10, 13, 20).date) == 110 * 60)
        // Nobody knows if this was the person or the locked phone.
        state.appClosed("Instagram", now: at(10, 18))
        #expect(state.isTodayKept)
        #expect(state.hasGaps)
        #expect(state.freeLeft(at: at(10, 18).date) == 155 * 60, "a locked phone costs little")
    }

    @Test func noAlarmAtNightForALockedPhone() {
        var state = freshState()
        _ = state.appOpened("Instagram", via: "test", now: at(10, 22))
        state.phoneLocked("Instagram", now: at(10, 22, 5).date)
        state.guardStopped("Instagram", isPhoneLocked: true, now: at(10, 23))
        #expect(state.signalTime(now: at(10, 23).date) == nil)
    }

    @Test func aGuardThatDiesOnAnOpenPhoneJustGoesOn() {
        var state = freshState()
        _ = state.appOpened("Instagram", via: "test", now: at(10, 12))
        state.phoneLocked("Instagram", now: at(10, 12, 10).date)
        state.guardStopped("Instagram", isPhoneLocked: false, now: at(10, 12, 20))
        #expect(!state.hasGaps)
        #expect(state.freeLeft(at: at(10, 12, 20).date) == 170 * 60)
    }

    @Test(arguments: [true, false]) func aLateReportDoesNotEndTheNewVisit(hasPass: Bool) {
        var state = hasPass ? newState() : freshState()
        _ = state.appOpened("Reddit", via: "test", now: at(10, 11))
        state.appClosed("Reddit", now: at(10, 11, 0, 5))
        if hasPass { state.startPass(for: instagram, minutes: 10, now: at(10, 12)) }
        _ = state.appOpened("Instagram", via: "test", now: at(10, 12, 0, 1))
        _ = state.appOpened("Instagram", via: "test", now: at(10, 12, 1))
        state.appClosed("Instagram", now: at(10, 12, 1, 0.5))
        #expect(state.openVisit("Instagram") != nil)
        #expect(state.hasGaps, "it could have been a very short visit")
        state.appClosed("Instagram", now: at(10, 12, 1, 6))
        #expect(state.openVisit("Instagram") == nil)
    }

    /// The new night is in the daytime, so the old wake-up time started a day already,
    /// and the end of the new night does not start another. The screen must not promise it.
    @Test func aNewBedtimeOpensWhenItSays() {
        var state = freshState()
        state.setNight(Night(start: 600, end: 1080))
        state.advance(to: at(11, 6, 30))
        #expect(state.settings.night.start == 600)
        state.today.freeUsed = 180 * 60
        for hour in [7, 8, 9] {
            let pass = state.startPass(for: instagram, minutes: 1, now: at(11, hour))
            #expect(pass != nil)
        }
        #expect(state.gate(at: at(11, 9, 30)) == .done(until: at(12, 18).date))
        #expect(state.gate(at: at(11, 12)) == .bedtime(until: at(11, 18).date))
        state.advance(to: at(11, 18))
        #expect(state.gate(at: at(11, 18)) == .done(until: at(12, 18).date))
        state.advance(to: at(12, 18))
        #expect(state.freeLeft(at: at(12, 18).date) == 180 * 60)
    }

    @Test func aPhoneLockedOvernightDoesNotUseUpTheNextDay() {
        var state = freshState()
        _ = state.appOpened("Instagram", via: "test", now: at(10, 22))
        state.phoneLocked("Instagram", now: at(10, 22, 5).date)
        state.guardStopped("Instagram", isPhoneLocked: true, now: at(11, 7))
        #expect(state.signalTime(now: at(11, 7).date) == nil)
        #expect(state.freeLeft(at: at(11, 9).date) == 180 * 60)
    }

    @Test func aLaterMorningIsShownTheEveningBefore() {
        var state = newState()
        state.setNight(Night(start: 1350, end: 540))
        #expect(state.gate(at: at(10, 23)) == .bedtime(until: at(11, 9).date))
        for hour in [13, 14, 15] { state.startPass(for: instagram, minutes: 1, now: at(10, hour)) }
        #expect(state.gate(at: at(10, 16)) == .done(until: at(11, 9).date))
        state.advance(to: at(11, 6, 30))
        #expect(state.gate(at: at(11, 6, 30)) == .bedtime(until: at(11, 9).date))
        state.settings.freeMinutes = 60
        state.advance(to: at(11, 9))
        guard case .free = state.gate(at: at(11, 9)) else { Issue.record("closed"); return }
    }

    /// Waking at 23:00 so far, and at 1:00 from now on.
    @Test func anEarlyNightGivesNoSecondDay() {
        var state = CoachState(now: at(10, 12))
        state.setNight(Night(start: 900, end: 1380))
        state.finishSetup(now: at(10, 12))
        state.setNight(Night(start: 0, end: 60))
        state.advance(to: at(10, 23))
        _ = state.appOpened("Instagram", via: "test", now: at(10, 23))
        state.appClosed("Instagram", now: at(10, 23, 59))
        state.advance(to: at(11, 1))
        #expect(state.freeLeft(at: at(11, 1).date) == 121 * 60)
        state.advance(to: at(12, 1))
        #expect(state.freeLeft(at: at(12, 1).date) == 180 * 60)
    }

    @Test func aFlightWestDoesNotCostADay() {
        var tokyo = newYork, angeles = newYork
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        angeles.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        var state = freshState(at(9, 12, in: tokyo))
        state.advance(to: at(10, 7, in: tokyo))
        state.today.freeUsed = 180 * 60
        state.advance(to: at(9, 18, in: angeles))
        #expect(state.freeLeft(at: at(9, 18, in: angeles).date) == 0)
        state.advance(to: at(10, 6, 30, in: angeles))
        #expect(state.freeLeft(at: at(10, 6, 30, in: angeles).date) > 0)
    }

    @Test func undoingBringsAPlannedRaiseBack() {
        var state = freshState()
        state.setFreeMinutes(195, now: at(10, 12).date)
        state.setFreeMinutes(60, now: at(10, 13).date)
        #expect(state.settings.nextFreeMinutes == nil)
        state.setFreeMinutes(180, now: at(10, 14).date)
        #expect(state.settings.nextFreeMinutes == 195)
        state.advance(to: at(11, 12))
        #expect(state.settings.freeMinutes == 195)
    }
}
