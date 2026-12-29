import Foundation
import Testing
@testable import CoachCore

@Suite struct ChallengeTests {
    private func week(_ challenge: Challenge, in state: CoachState = freshState()) -> CoachState {
        var state = state
        state.startWeek(challenge, now: at(10, 12))
        return state
    }

    @Test func aPerfectWeekIsWorthTenDaysAndBringsAVisitor() {
        var state = week(.fewer)
        state.settings.freeMinutes = 120
        #expect(state.countsToday)
        for day in 11...16 {
            state.advance(to: at(day, 12))
            #expect(state.experience == (day - 10) * 20)
            #expect(state.level == (day < 15 ? 1 : 2))
        }
        #expect(state.finishedWeek == nil)
        state.advance(to: at(17, 12))
        #expect(state.level == 3)
        #expect(state.levelProgress == 0)
        #expect(state.finishedWeek?.isPerfect == true)
        #expect(state.finishedWeek?.experience == 200)
        #expect(state.runningWeek == nil)
        #expect(state.visitors == [.balloon])
        state.seeResult()
        #expect(state.finishedWeek == nil)
    }

    @Test func aBadDayEarnsNothingAndTheWeekGoesOn() {
        var state = week(.fewer)
        state.startPass(for: instagram, minutes: 5, isEmergency: true, now: at(10, 23))
        #expect(!state.isTodayGood(at: at(10, 23).date))
        state.advance(to: at(11, 12))
        #expect(state.week?.days == [false])
        state.advance(to: at(17, 12))
        #expect(state.finishedWeek?.goodDays == 6)
        #expect(state.experience == 6 * 13)
        #expect(state.visitors.isEmpty)
    }

    @Test func oneChallengeAtATimeAndTheDayBelongsToTheNight() {
        var state = week(.fewer)
        state.startWeek(.evenings, now: at(10, 13))
        #expect(state.week?.challenge == .fewer)
        state.advance(to: at(11, 6, 29))
        #expect(state.week?.days.count == 0)
        state.advance(to: at(11, 6, 30))
        #expect(state.week?.days == [true])
    }

    @Test func nobodyStartsBeforeTheSetup() {
        var state = CoachState(now: at(10, 12))
        state.startWeek(.fewer, now: at(10, 12))
        #expect(state.week == nil)
    }

    @Test func aLongAbsenceFinishesOnlyOneWeek() {
        var state = week(.fewer)
        state.advance(to: at(200, 7))
        #expect(state.experience == 10 * 13)
        #expect(state.visitors.count == 1)
    }

    @Test func theClockCannotEarnADayTwice() {
        var state = week(.fewer)
        state.advance(to: at(13, 12))
        #expect(state.experience == 3 * 13)
        state.advance(to: at(10, 12))
        state.advance(to: at(13, 12))
        #expect(state.experience == 3 * 13)
        state.advance(to: at(14, 12))
        #expect(state.experience == 4 * 13)
        state.advance(to: at(17, 12))
        #expect(state.experience == 10 * 13)
        // Back in the days of the last week, a new one must not count them again.
        state.advance(to: at(12, 12))
        state.startWeek(.fewer, now: at(12, 12))
        #expect(!state.countsToday)
    }

    @Test func aChangedBedtimeDoesNotEarnADayTwice() {
        var state = week(.fewer)
        state.setNight(Night(start: 60, end: 540))
        for (day, hour) in [(11, 6), (11, 7), (11, 9), (11, 12), (12, 8)] { state.advance(to: at(day, hour)) }
        #expect(state.experience == 1 * 13)
        state.advance(to: at(12, 9))
        #expect(state.experience == 2 * 13)
    }

    @Test func onePassADayIsFineTwoAreNot() {
        var state = week(.fewer, in: newState())
        state.startPass(for: instagram, minutes: 5, now: at(10, 13))
        #expect(state.isTodayGood(at: at(10, 13).date))
        state.startPass(for: instagram, minutes: 5, now: at(10, 15))
        #expect(!state.isTodayGood(at: at(10, 15).date))
        state.advance(to: at(11, 12))
        #expect(state.experience == 0 * 13)
    }

    @Test func aLighterWeekCountsTheOpenAppToo() {
        var state = week(.lighter)
        // A fifth less than 3 hours is 2 h 24 min, in steps of five.
        #expect(state.week?.goal.minutes == 140)
        _ = state.appOpened("Instagram", via: "test", now: at(10, 13))
        #expect(state.isTodayGood(at: at(10, 15, 20).date))
        #expect(state.usedMinutes(at: at(10, 15, 20).date) == 140)
        #expect(!state.isTodayGood(at: at(10, 15, 22).date))
        state.appClosed("Instagram", now: at(10, 15, 22))
        #expect(!state.isTodayGood(at: at(10, 20).date))
        state.advance(to: at(11, 12))
        #expect(state.week?.days == [false])
        #expect(state.recentMinutes == [142])
    }

    @Test func theLighterWeekLearnsFromTheLastDays() {
        var state = freshState()
        for day in 10...12 {
            _ = state.appOpened("Instagram", via: "test", now: at(day, 13))
            state.appClosed("Instagram", now: at(day, 14, 40))
        }
        #expect(state.nextGoal.minutes == 140, "two days are too few")
        state.advance(to: at(13, 12))
        #expect(state.recentMinutes == [100, 100, 100])
        #expect(state.nextGoal.minutes == 80)
        for day in 14...40 { state.advance(to: at(day, 12)) }
        #expect(state.recentMinutes?.count == 7)
        #expect(state.nextGoal.minutes == 10, "never less than that")
    }

    @Test func calmEveningsEndAnHourBeforeBedtime() {
        for (hour, minute, good) in [(21, 29, true), (21, 31, false)] {
            var state = week(.evenings)
            _ = state.appOpened("Instagram", via: "test", now: at(10, hour, minute))
            #expect(state.isTodayGood(at: at(10, hour, minute).date) == good)
            state.appClosed("Instagram", now: at(10, hour, minute + 5))
            state.advance(to: at(11, 12))
            #expect(state.week?.days == [good])
            #expect(state.isTodayGood(at: at(11, 12).date))
        }
    }

    @Test func anAppThatWasStoppedInTheEveningIsNoLoss() {
        var state = week(.evenings, in: newState())
        let answer1 = state.appOpened("Instagram", via: "test", now: at(10, 22))
        #expect(answer1)
        #expect(state.isTodayGood(at: at(10, 22).date))
    }

    @Test func aLostDayIsNotTheFirstOne() {
        var state = newState()
        state.startPass(for: instagram, minutes: 5, isEmergency: true, now: at(10, 13))
        state.startWeek(.fewer, now: at(10, 14))
        #expect(!state.countsToday)
        state.advance(to: at(11, 12))
        #expect(state.week?.days.isEmpty == true)
        #expect(state.countsToday)
        state.advance(to: at(18, 12))
        #expect(state.experience == 10 * 40)
    }

    @Test func theNextWeekStartsOnTheDayAfterTheLast() {
        var state = week(.fewer)
        state.advance(to: at(17, 12))
        state.startWeek(.lighter, now: at(17, 12))
        #expect(state.countsToday)
        state.advance(to: at(24, 12))
        #expect(state.experience == 10 * 13 + 10 * 17)
        #expect(state.visitors == [.balloon, .birds])
    }
}

@Suite struct FairnessTests {
    private func state(free: Int) -> CoachState {
        var state = freshState()
        state.settings.freeMinutes = free
        return state
    }

    @Test func halfTheTimeEarnsDouble() {
        #expect([15, 60, 120, 240, 420, 480].map(Rules.experience(minutes:)) == [40, 40, 20, 10, 5, 5])
        for (free, earned) in [(60, 400), (120, 200), (420, 50)] {
            var state = state(free: free)
            state.startWeek(.fewer, now: at(10, 12))
            state.advance(to: at(17, 12))
            #expect(state.experience == earned)
        }
    }

    @Test func muchFreeTimeMakesTheGoalsHarder() {
        let much = state(free: 420).nextGoal, some = state(free: 120).nextGoal, little = state(free: 60).nextGoal
        #expect(much.minutes == 290 && some.minutes == 95 && little.minutes == 50)
        #expect(much.passes == 0 && some.passes == 1 && little.passes == 1)
        #expect(much.evening == 120 && some.evening == 60 && little.evening == 60)
    }

    @Test func loweringTheLimitLateEarnsNoMore() {
        var state = state(free: 240)
        state.startWeek(.fewer, now: at(10, 12))
        state.setFreeMinutes(15, now: at(10, 22).date)
        state.advance(to: at(11, 12))
        #expect(state.experience == 10)
        state.advance(to: at(12, 12))
        #expect(state.experience == 50, "from the next day it counts")
    }
}

@Suite struct RewardsTests {
    @Test func levelsBringGiftsAndGates() {
        var state = freshState()
        state.choose(Place.seaside)
        state.choose(Costume.explorer)
        #expect(state.place == .hills && state.costume == nil)
        state.rewards = Rewards(experience: 399)
        #expect(state.level == 4 && state.levelProgress == 99)
        #expect(!state.has(Place.seaside))
        state.rewards?.experience += 1
        state.choose(Place.seaside)
        state.choose(Costume.chef)
        #expect(state.place == .seaside && state.costume == .chef)
        state.choose(Costume.king)
        #expect(state.costume == .chef)
        #expect(state.title.name == "Door Opener")
        state.rewards?.experience = 99_999
        #expect(state.title.name == "Master of Time")
        state.choose(nil)
        #expect(state.costume == nil)
    }

    @Test func everyLevelOfThePathBringsSomething() {
        #expect(Place.allCases.map(\.level) == [1, 5, 10, 15, 20, 25])
        let gifts = Place.allCases.map(\.level) + Costume.allCases.map(\.level) + Honor.all.map(\.level)
        #expect(Set(gifts) == Set(1...Rules.pathEnd))
    }

    @Test func thePathWaitsUntilItIsSeen() {
        var state = freshState()
        state.rewards = Rewards(experience: 250)
        #expect(state.level == 3 && state.seenLevel == 1)
        state.seePath()
        #expect(state.seenLevel == 3)
    }

    /// Data as the version before saved it, with a tree and a grove.
    @Test func treesOfTheLastVersionBecomeExperience() throws {
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(freshState())) as? [String: Any])
        json["tree"] = ["goal": 14, "kept": 3, "lastDay": 20000]
        json["grove"] = [["id": "6F1B7C52-3C0B-4B7E-9A53-0E6C5D0F7A11", "goal": 7, "date": 0]]
        json["celebrated"] = 1
        var state = try JSONDecoder().decode(CoachState.self, from: JSONSerialization.data(withJSONObject: json))
        state.advance(to: at(10, 13))
        #expect(state.experience == 200)
        state.advance(to: at(10, 14))
        #expect(state.tree == nil && state.grove == nil)
    }
}
