import Foundation
import Testing
@testable import CoachCore

/// The end of a visit: a notice before it, and a notification that brings our app.
@Suite struct TimeUpTests {
    private func inside(_ start: Moment = at(10, 12), minutes: Int = 180) -> CoachState {
        var state = freshState()
        state.settings.freeMinutes = minutes
        _ = state.appOpened("Instagram", via: "test", now: start)
        return state
    }

    @Test func anAutomationThatStoppedIsNoticed() {
        var state = freshState()
        let first = state.timeChecked(isPhoneLocked: false, now: at(10, 12))
        #expect(!first && state.hasSeenNotice == true)
        state.alarmAnswered(now: at(10, 12, 1).date)
        #expect(state.hasSeenNotice == true, "it did run, only our app did not come")
        state.alarmAnswered(now: at(10, 14).date)
        #expect(state.hasSeenNotice == false)
        _ = state.timeChecked(isPhoneLocked: false, now: at(10, 15))
        #expect(state.hasSeenNotice == true)
    }

    @Test func freeTimeWarnsFiveMinutesBefore() {
        let signal = inside().signal(now: at(10, 12, 1).date)
        #expect(signal?.end == at(10, 15).date)
        #expect(signal?.notice == at(10, 14, 55).date)
        #expect(signal?.isQuiet == false)
    }

    @Test func aPassWarnsOneMinuteBefore() {
        var state = newState()
        state.startPass(for: instagram, minutes: 8, now: at(10, 12))
        #expect(state.signal(now: at(10, 12).date)?.notice == at(10, 12, 7).date)
        _ = state.appOpened("Instagram", via: "test", now: at(10, 12, 0, 1))
        #expect(state.signal(now: at(10, 12, 1).date)?.notice == at(10, 12, 7).date)
    }

    @Test(arguments: [(6, 1), (5, 4), (3, 2)]) func littleTimeIsWarnedInTime(minutes: Int, after: Int) {
        #expect(inside(minutes: minutes).signal(now: at(10, 12).date)?.notice == at(10, 12, after).date)
    }

    @Test func aMinuteIsTooShortForAWarning() {
        #expect(inside(minutes: 1).signal(now: at(10, 12).date)?.notice == nil)
    }

    @Test func bedtimeIsWarnedToo() {
        #expect(inside(at(10, 22)).signal(now: at(10, 22).date)?.notice == at(10, 22, 25).date)
    }

    @Test func theAppComesOnlyWhenTheTimeIsUp() {
        var state = inside()
        let comes1 = state.timeChecked(isPhoneLocked: false, now: at(10, 14, 55))
        #expect(!comes1, "that was the warning")
        #expect(state.timeUpCount == nil)
        let comes2 = state.timeChecked(isPhoneLocked: false, now: at(10, 15, 0, 1))
        #expect(comes2)
        #expect(state.timeUpCount == 1)
        state.cameToFront(now: at(10, 15, 0, 2))
        #expect(state.signal(now: at(10, 15, 0, 3).date) == nil, "so the alarm does not ring")
        state.appClosed("Instagram", now: at(10, 15, 0, 3))
        #expect(state.isTodayKept)
    }

    @Test func nobodyInsideMeansNothingToDo() {
        var state = inside()
        state.appClosed("Instagram", now: at(10, 13))
        #expect(state.signal(now: at(10, 13).date) == nil)
        let comes3 = state.timeChecked(isPhoneLocked: false, now: at(10, 15, 0, 1))
        #expect(!comes3)
    }

    @Test func aLockedPhoneDoesNotRingAndIsNotHeldAgainstAnyone() {
        var state = inside()
        let comes4 = state.timeChecked(isPhoneLocked: true, now: at(10, 15, 0, 1))
        #expect(!comes4)
        #expect(state.signal(now: at(10, 15, 0, 1).date) == .init(quietly: at(10, 15, 5, 1).date))
        let comes5 = state.timeChecked(isPhoneLocked: true, now: at(10, 15, 5, 2))
        #expect(!comes5)
        #expect(state.signal(now: at(10, 15, 5, 2).date) == .init(quietly: at(10, 15, 15, 2).date))
        state.appClosed("Instagram", now: at(10, 18))
        #expect(state.isTodayKept)
    }

    @Test func unlockingAfterTheEndIsNoticed() {
        var state = inside()
        _ = state.timeChecked(isPhoneLocked: true, now: at(10, 15, 0, 1))
        let comes6 = state.timeChecked(isPhoneLocked: false, now: at(10, 15, 5, 2))
        #expect(comes6)
        #expect(state.signal(now: at(10, 15, 5, 3).date)?.isQuiet == false, "now the alarm may ring")
        let over7 = state.appClosed("Instagram", now: at(10, 15, 5, 7))
        #expect(over7 == 5)
        #expect(state.isTodayKept)
    }

    @Test func aPhoneLockedAllNightStaysQuiet() {
        var state = inside(at(10, 22))
        state.plant(goal: 7, now: at(10, 22))
        var now = at(10, 22, 30, 1), checks = 0
        while now.date < at(11, 7).date {
            let comes8 = state.timeChecked(isPhoneLocked: true, now: now)
            #expect(!comes8)
            guard let next = state.signal(now: now.date) else { Issue.record("stopped looking"); return }
            #expect(next.isQuiet)
            now = Moment(next.end, calendar: newYork)
            checks += 1
        }
        #expect(checks < 10)
        state.appClosed("Instagram", now: at(11, 7, 30))
        #expect(state.isTodayKept)
        #expect(state.freeLeft(at: at(11, 8).date) == 180 * 60)
    }

    /// Saved by the version with the guard.
    @Test func aVisitSavedByAnEarlierVersionIsRead() throws {
        var saved = try JSONSerialization.jsonObject(with: JSONEncoder().encode(inside())) as! [String: Any]
        var visits = saved["visits"] as! [String: [String: Any]]
        visits["Instagram"]!["isUnsure"] = true
        visits["Instagram"]!["id"] = UUID().uuidString
        saved["visits"] = visits
        saved["pausedApp"] = "Instagram"
        saved["hasSeenNotice"] = nil
        let state = try JSONDecoder().decode(CoachState.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(state.openVisit("Instagram") != nil)
        #expect(state.doorProblem == .neverClosed)
    }
}
