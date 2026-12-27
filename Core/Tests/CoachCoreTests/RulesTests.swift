import Foundation
import Testing
@testable import CoachCore

@Suite struct DayTests {
    @Test func dayStartsAtHalfPastSix() {
        #expect(at(11, 6, 29).day == at(10, 12).day)
        #expect(at(11, 6, 30).day == at(10, 12).day + 1)
        #expect(at(11, 0, 0).day == at(10, 23, 59).day)
    }

    @Test func bedtimeCrossesMidnight() {
        #expect(!at(10, 22, 29).isBedtime)
        #expect(at(10, 22, 30).isBedtime)
        #expect(at(11, 3).isBedtime)
        #expect(at(11, 6, 29).isBedtime)
        #expect(!at(11, 6, 30).isBedtime)
    }

    @Test func nextMorning() {
        #expect(at(10, 12).nextMorning == at(11, 6, 30).date)
        #expect(at(10, 23).nextMorning == at(11, 6, 30).date)
        #expect(at(11, 2).nextMorning == at(11, 6, 30).date)
    }

    @Test(arguments: ["America/New_York", "Asia/Tokyo", "Pacific/Auckland", "Pacific/Honolulu", "Asia/Kolkata", "UTC"])
    func everyDayOfTheYearIsOneMoreThanTheLast(zone: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        for day in 1..<366 {
            #expect(at(day + 1, 7, in: calendar).day == at(day, 7, in: calendar).day + 1)
            #expect(at(day + 1, 6, 29, in: calendar).day == at(day, 6, 30, in: calendar).day)
        }
    }

    @Test func otherCalendarsCountTheSame() {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = newYork.timeZone
        let date = at(10, 12).date
        #expect(Moment(date, calendar: buddhist).day == Moment(date, calendar: newYork).day)
    }
}

@Suite struct GateTests {
    @Test func freshDayIsOpen() {
        #expect(newState().gate(at: at(10, 12)) == .open(maxMinutes: 10))
    }

    @Test func waitsBetweenPassesThenOpensAgain() {
        var state = newState()
        state.startPass(for: instagram, minutes: 10, now: at(10, 12))
        guard case .running = state.gate(at: at(10, 12, 9)) else { Issue.record("not running"); return }
        #expect(state.gate(at: at(10, 12, 10)) == .waiting(until: at(10, 12, 25).date))
        #expect(state.gate(at: at(10, 12, 25)) == .open(maxMinutes: 10))
    }

    @Test func threePassesThenDone() {
        var state = newState()
        for hour in [12, 13, 14] {
            let pass = state.startPass(for: instagram, minutes: 2, now: at(10, hour))
            #expect(pass != nil)
        }
        #expect(state.passesLeft == 0)
        #expect(state.minutesLeft == 24)
        #expect(state.gate(at: at(10, 15)) == .done(until: at(11, 6, 30).date))
        let fourth = state.startPass(for: instagram, minutes: 2, now: at(10, 15))
        #expect(fourth == nil)
    }

    @Test func passIsCutToTheRules() {
        var state = newState()
        #expect(state.startPass(for: instagram, minutes: 99, now: at(10, 12))?.minutes == 10)
        var second = newState()
        #expect(second.startPass(for: instagram, minutes: -4, now: at(10, 12))?.minutes == 1)
    }

    @Test func passEndsBeforeBedtime() {
        var state = newState()
        #expect(state.gate(at: at(10, 22, 26)) == .open(maxMinutes: 4))
        #expect(state.startPass(for: instagram, minutes: 10, now: at(10, 22, 26))?.end == at(10, 22, 30).date)
        #expect(newState().gate(at: at(10, 22, 29, 30)) == .bedtime(until: at(11, 6, 30).date))
        #expect(newState().gate(at: at(11, 2)) == .bedtime(until: at(11, 6, 30).date))
    }

    @Test func waitThatReachesBedtimeMeansDone() {
        var state = newState()
        state.startPass(for: instagram, minutes: 5, now: at(10, 22, 12))
        #expect(state.gate(at: at(10, 22, 18)) == .done(until: at(11, 6, 30).date))
    }

    @Test func finishingEarlyGivesMinutesBack() {
        var state = newState()
        state.startPass(for: instagram, minutes: 10, now: at(10, 12))
        state.finishPass(now: at(10, 12, 3, 20).date)
        #expect(state.minutesLeft == 26)
        #expect(state.passesLeft == 2)
        #expect(state.gate(at: at(10, 12, 4)) == .waiting(until: at(10, 12, 18, 20).date))
    }

    @Test func cancelledPassCostsNothing() {
        var state = newState()
        state.startPass(for: instagram, minutes: 10, now: at(10, 12))
        state.cancelPass(now: at(10, 12, 0, 2).date)
        #expect(state.gate(at: at(10, 12, 0, 3)) == .open(maxMinutes: 10))
        #expect(state.passesLeft == 3)
    }

    @Test func aFinishedPassCannotBeCancelled() {
        var state = newState()
        state.startPass(for: instagram, minutes: 2, now: at(10, 12))
        state.cancelPass(now: at(10, 12, 3).date)
        #expect(state.passesLeft == 2)
    }

    @Test func secondPassCannotStartWhileOneRuns() {
        var state = newState()
        state.startPass(for: instagram, minutes: 5, now: at(10, 12))
        let second = state.startPass(for: reddit, minutes: 5, now: at(10, 12, 1))
        let emergency = state.startPass(for: reddit, minutes: 5, isEmergency: true, now: at(10, 12, 1))
        #expect(second == nil)
        #expect(emergency == nil)
    }
}

@Suite struct EmergencyTests {
    @Test func worksOnceAtBedtimeAndCostsNoNormalPass() {
        var state = newState()
        let pass = state.startPass(for: instagram, minutes: 60, isEmergency: true, now: at(10, 23))
        #expect(pass?.minutes == 5)
        #expect(!state.hasEmergencyPass)
        #expect(!state.isTodayKept)
        #expect(state.passesLeft == 3)
        #expect(state.minutesLeft == 30)
        let again = state.startPass(for: instagram, minutes: 5, isEmergency: true, now: at(11, 2))
        #expect(again == nil)
    }

    @Test func comesBackInTheMorning() {
        var state = newState()
        state.startPass(for: instagram, minutes: 5, isEmergency: true, now: at(10, 23))
        state.advance(to: at(11, 6, 30))
        #expect(state.hasEmergencyPass)
    }

    @Test func doesNotMakeANormalPassWait() {
        var state = newState()
        state.startPass(for: instagram, minutes: 5, isEmergency: true, now: at(10, 12))
        #expect(state.gate(at: at(10, 12, 6)) == .open(maxMinutes: 10))
    }
}

@Suite struct ClockTests {
    @Test func turningTheClockBackGivesNothing() {
        var state = newState()
        state.startPass(for: instagram, minutes: 10, now: at(10, 12))
        state.advance(to: at(9, 12))
        #expect(state.passesLeft == 2)
        state.advance(to: at(10, 12))
        #expect(state.passesLeft == 3, "a new day by the clock")
    }

    @Test func clockSetBackDoesNotLockForLong() {
        var state = newState()
        state.startPass(for: instagram, minutes: 10, now: at(10, 20))
        #expect(state.gate(at: at(10, 12)) == .open(maxMinutes: 10))
    }

    @Test func aSmallClockCorrectionDoesNotSkipTheWait() {
        var state = newState()
        state.startPass(for: instagram, minutes: 5, now: at(10, 12))
        #expect(state.gate(at: at(10, 12, 5)) == .waiting(until: at(10, 12, 20).date))
        state.finishPass(now: at(10, 12, 1).date)
        #expect(state.gate(at: at(10, 11, 59)) == .waiting(until: at(10, 12, 16).date))
    }

    @Test func jumpingBackAndForthDoesNotGrowTheTreeTwice() {
        var state = newState()
        state.plant(goal: 7, now: at(10, 12))
        state.advance(to: at(13, 12))
        #expect(state.tree?.kept == 3)
        state.advance(to: at(10, 12))
        state.advance(to: at(13, 12))
        #expect(state.tree?.kept == 3)
        state.advance(to: at(14, 12))
        #expect(state.tree?.kept == 4)
    }

    @Test func passStillRunsAcrossAnHourChange() {
        // Clocks go forward on March 14, 2027 at 2 AM.
        var state = newState(at(13, 12, month: 3))
        state.startPass(for: instagram, minutes: 5, isEmergency: true, now: at(14, 1, 58, month: 3))
        #expect(state.pass?.end == at(14, 1, 58, month: 3).date.addingTimeInterval(300))
        #expect(at(14, 6, 30, month: 3).day == at(13, 12, month: 3).day + 1)
        #expect(at(14, 1, 58, month: 3).nextMorning == at(14, 6, 30, month: 3).date)
    }
}

@Suite struct TreeTests {
    @Test func growsOnKeptDaysAndWaitsOnMissedOnes() {
        var state = newState()
        state.plant(goal: 7, now: at(10, 12))
        #expect(state.tree?.kept == 0)
        state.advance(to: at(11, 12))
        #expect(state.tree?.kept == 1)
        state.startPass(for: instagram, minutes: 5, isEmergency: true, now: at(11, 13))
        state.advance(to: at(12, 12))
        #expect(state.tree?.kept == 1)
        state.advance(to: at(13, 12))
        #expect(state.tree?.kept == 2)
    }

    @Test func bedtimeStillBelongsToTheOldDay() {
        var state = newState()
        state.plant(goal: 7, now: at(10, 12))
        state.advance(to: at(11, 6, 29))
        #expect(state.tree?.kept == 0)
        state.advance(to: at(11, 6, 30))
        #expect(state.tree?.kept == 1)
    }

    @Test func finishedTreeMovesToTheGrove() {
        var state = newState()
        state.plant(goal: 7, now: at(10, 12))
        state.advance(to: at(17, 7))
        #expect(state.tree == nil)
        #expect(state.grove.map(\.goal) == [7])
        state.plant(goal: 14, now: at(17, 7))
        #expect(state.tree?.goal == 14)
        #expect(state.tree?.kept == 0)
    }

    @Test func longAbsenceFinishesOnlyOneTree() {
        var state = newState()
        state.plant(goal: 7, now: at(10, 12))
        state.advance(to: at(200, 7))
        #expect(state.grove.count == 1)
    }

    @Test func onlyOneTreeAndOnlyRealGoals() {
        var state = newState()
        state.plant(goal: 5, now: at(10, 12))
        #expect(state.tree == nil)
        state.plant(goal: 7, now: at(10, 12))
        state.plant(goal: 30, now: at(10, 12))
        #expect(state.tree?.goal == 7)
    }

    @Test func overstayingAMinuteIsForgivenMoreIsNot() {
        for (second, kept) in [(60.0, true), (61.0, false)] {
            var state = newState()
            state.startPass(for: instagram, minutes: 1, now: at(10, 12))
            _ = state.appOpened("Instagram", via: "test", now: at(10, 12, 0, 1))
            state.appClosed("Instagram", now: at(10, 12, 1, second))
            #expect(state.isTodayKept == kept)
            #expect(state.overstayedToday == !kept)
        }
    }

    @Test func stayingOvernightSpoilsTheNewDay() {
        var state = newState()
        state.plant(goal: 7, now: at(10, 12))
        state.startPass(for: instagram, minutes: 5, now: at(10, 22, 20))
        _ = state.appOpened("Instagram", via: "test", now: at(10, 22, 21))
        state.appClosed("Instagram", now: at(11, 7))
        #expect(!state.isTodayKept)
    }
}
