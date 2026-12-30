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
        #expect(state.countsToday && state.stake.experience == 200 && state.stake.coins == 40)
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
        #expect(state.gate(at: at(10, 15)) == .held(until: at(11, 6, 30).date))
        let second = state.startPass(for: instagram, minutes: 5, now: at(10, 15))
        #expect(second == nil)
        state.advance(to: at(11, 12))
        #expect(state.week?.days == [true])
    }

    @Test func aLighterWeekCountsTheOpenAppToo() {
        var state = week(.lighter)
        // A fifth less than 3 hours is 2 h 24 min, in steps of five.
        #expect(state.week?.goal.minutes == 140)
        _ = state.appOpened("Instagram", via: "test", now: at(10, 13))
        #expect(state.isTodayGood(at: at(10, 15, 20).date))
        #expect(state.usedMinutes(at: at(10, 15, 20).date) == 140)
        // What is past the end only counts once the closing is known.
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
        #expect(state.nextGoal(isHard: false).minutes == 140, "two days are too few")
        state.advance(to: at(13, 12))
        #expect(state.recentMinutes == [100, 100, 100])
        #expect(state.nextGoal(isHard: false).minutes == 80)
        for day in 14...40 { state.advance(to: at(day, 12)) }
        #expect(state.recentMinutes?.count == 7)
        #expect(state.nextGoal(isHard: false).minutes == 30, "never less than that")
    }

    @Test func calmEveningsHoldTheDoorAnHourBeforeBedtime() {
        var state = week(.evenings)
        let early = state.appOpened("Instagram", via: "test", now: at(10, 21))
        #expect(!early)
        #expect(state.signal(now: at(10, 21).date)?.end == at(10, 21, 30).date)
        // Still inside when the quiet hour begins: Knock comes to the front.
        let isUp = state.timeChecked(isPhoneLocked: false, now: at(10, 21, 30))
        #expect(isUp)
        state.appClosed("Instagram", now: at(10, 21, 30, 5))
        #expect(state.isTodayGood(at: at(10, 21, 31).date))
        let late = state.appOpened("Instagram", via: "test", now: at(10, 21, 40))
        #expect(late)
        #expect(state.gate(at: at(10, 21, 40)) == .held(until: at(11, 6, 30).date))
        #expect(state.gate(at: at(10, 22, 40)) == .bedtime(until: at(11, 6, 30).date))
        state.advance(to: at(11, 12))
        #expect(state.week?.days == [true])
        // Leaving opens the door again, with the rules as always.
        _ = state.appOpened("Instagram", via: "test", now: at(11, 21, 40))
        state.leaveWeek(now: at(11, 21, 41))
        #expect(state.gate(at: at(11, 21, 41)) == .free(180 * 60))
    }

    @Test func quietMorningsHoldTheDoorAfterTheNight() {
        var state = week(.mornings)
        state.advance(to: at(11, 6, 40))
        #expect(state.gate(at: at(11, 6, 40)) == .held(until: at(11, 7, 30).date))
        let early = state.appOpened("Instagram", via: "test", now: at(11, 7, 29))
        #expect(early)
        let later = state.appOpened("Instagram", via: "test", now: at(11, 7, 30))
        #expect(!later)
        state.appClosed("Instagram", now: at(11, 7, 40))
        state.advance(to: at(12, 12))
        #expect(state.week?.days == [true, true])
        // Opened early before the challenge started: tomorrow is the first day.
        var other = freshState(at(10, 6, 40))
        _ = other.appOpened("Instagram", via: "test", now: at(10, 6, 45))
        other.appClosed("Instagram", now: at(10, 6, 50))
        other.startWeek(.mornings, now: at(10, 12))
        #expect(!other.countsToday)
    }

    @Test func aLighterWeekHoldsTheDoorAtItsLimit() {
        var state = week(.lighter)
        #expect(state.gate(at: at(10, 13)) == .free(140 * 60))
        _ = state.appOpened("Instagram", via: "test", now: at(10, 13))
        #expect(state.signal(now: at(10, 13).date)?.end == at(10, 15, 20).date)
        state.appClosed("Instagram", now: at(10, 15, 20))
        #expect(state.gate(at: at(10, 16)) == .held(until: at(11, 6, 30).date))
        // The emergency pass still works. It costs the day, not the challenge.
        let pass = state.startPass(for: instagram, minutes: 5, isEmergency: true, now: at(10, 16))
        #expect(pass != nil)
        #expect(state.gate(at: at(10, 17)) != .held(until: at(11, 6, 30).date))
        state.advance(to: at(11, 12))
        #expect(state.week?.days == [false] && state.runningWeek != nil)
    }

    @Test func everyFifthLevelAsksForALittleLess() {
        var state = freshState()
        let now = at(10, 12).date
        state.settings.freeMinutes = 120
        #expect(state.lessMinutes == nil)
        state.rewards = Rewards(experience: 400)
        #expect(state.lessMinutes == 105)
        state.answerLess(true, now: now)
        #expect(state.settings.freeMinutes == 105 && state.experience == 500)
        #expect(state.lessMinutes == nil)
        state.answerLess(true, now: now)
        #expect(state.settings.freeMinutes == 105)
        state.rewards?.experience = 900
        state.answerLess(false, now: now)
        #expect(state.settings.freeMinutes == 105 && state.lessMinutes == nil)
        state.rewards?.experience = 1_400
        state.settings.freeMinutes = 40
        #expect(state.lessMinutes == 30)
        state.settings.freeMinutes = 30
        #expect(state.lessMinutes == nil, "half an hour is little enough")
    }

    @Test func threeOffersThatChangeEveryWeek() {
        var state = freshState()
        var seen: Set<Offer> = []
        for week in 0..<12 {
            state.advance(to: at(10 + week * 7, 12))
            let offers = state.offers
            #expect(offers.count == 3 && Set(offers.map(\.challenge)).count == 3)
            #expect((1...2).contains(offers.count(where: \.isHard)))
            let worth = offers.map { state.experience(for: $0.challenge, goal: state.nextGoal(isHard: $0.isHard), isHard: $0.isHard) }
            #expect(worth == worth.sorted())
            seen.formUnion(offers)
        }
        #expect(seen.count == 8)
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
        let much = state(free: 420).nextGoal(isHard: false), some = state(free: 120).nextGoal(isHard: false), little = state(free: 60).nextGoal(isHard: false)
        #expect(much.minutes == 290 && some.minutes == 95 && little.minutes == 50)
        #expect(much.passes == 1 && some.passes == 1 && little.passes == 1)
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
        #expect(state.place == .hills)
        state.rewards = Rewards(experience: 399)
        #expect(state.level == 4 && state.levelProgress == 99)
        #expect(!state.has(Place.seaside))
        state.rewards?.experience += 1
        state.choose(Place.seaside)
        #expect(state.place == .seaside)
        #expect(state.title == nil)
        state.rewards?.experience = 99_999
        #expect(state.title == .diamond)
    }

    @Test func costumesAreBoughtWithCoinsAndTheFinerOnesNeedALevel() {
        var state = freshState()
        let now = at(10, 12).date
        #expect(state.coins == 0 && Rules.coins(level: 1) == 0)
        state.buy(.explorer, now: now)
        state.choose(.explorer)
        #expect(state.costume == nil && state.costumes.isEmpty)
        // Levels 2, 3 with its chest, and 4 to 6.
        state.rewards = Rewards(experience: 500)
        #expect(state.coins == 20 + 100 + 20 + 20 + 20 + 100)
        state.buy(.explorer, now: now)
        #expect(state.costume == .explorer && state.coins == 200)
        state.buy(.explorer, now: now)
        #expect(state.coins == 200 && state.costumes == [.explorer])
        state.choose(nil)
        #expect(state.costume == nil)
        state.choose(.explorer)
        #expect(state.costume == .explorer)
        // Coins alone are not enough.
        state.rewards?.coins = 5_000
        #expect(!state.canBuy(.ninja))
        state.rewards?.experience = 900
        #expect(state.canBuy(.ninja) && !state.canBuy(.hero))
        state.rewards?.experience = 3_900
        #expect(state.canBuy(.timekeeper))
    }

    /// Whatever challenges it took: the end of the path brings the same coins to everyone, they
    /// buy everything, and none is left.
    @Test func everyJourneyEndsWithTheWholeWardrobeAndNoCoinLeft() {
        var dice = Dice(state: 11)
        for free in [30, 45, 60, 90, 120, 180, 300, 480] {
            var state = freshState(), day = 10
            state.settings.freeMinutes = free
            while state.level < Rules.pathEnd, day < 3_000 {
                if state.runningWeek == nil, state.daysUntilNextWeek == 0 {
                    state.seeResult()
                    let offer = state.offers.randomElement(using: &dice)!
                    state.startWeek(offer.challenge, isHard: offer.isHard, now: at(day, 12))
                    #expect(state.runningWeek != nil)
                }
                if Int.random(in: 0..<40, using: &dice) == 0 { state.leaveWeek(now: at(day, 13)) }
                if state.lessMinutes != nil { state.answerLess(Bool.random(using: &dice), now: at(day, 13).date) }
                if Bool.random(using: &dice), let costume = Costume.allCases.filter(state.canBuy).randomElement(using: &dice) { state.buy(costume, now: at(day, 13).date) }
                #expect(state.coins >= 0)
                day += 1
                state.advance(to: at(day, 12))
            }
            #expect(state.level >= Rules.pathEnd, "\(free)")
            let missing = Costume.allCases.filter { !state.has($0) }
            #expect(state.coins == missing.reduce(0) { $0 + $1.rank.price }, "\(free) minutes, day \(day)")
            for costume in missing.shuffled(using: &dice) { state.buy(costume, now: at(day, 13).date) }
            #expect(state.costumes.count == Costume.allCases.count && state.coins == 0)
            // Later there is nothing to buy, so there are no more coins.
            state.rewards?.experience += 5_000
            #expect(state.coins == 0 && state.coins(for: 200) == 0)
        }
    }

    /// Earlier versions paid the coins of challenges on their own.
    @Test func nobodyLosesCoinsWithTheNewPrices() throws {
        for (experience, coins, spent) in [(0, 0, 0), (260, 40, 60), (260, 104, 0), (1_700, 700, 510), (3_900, 1_560, 4_000), (5_000, 2_000, 0)] {
            var state = freshState()
            state.rewards = Rewards(experience: experience, coins: coins, spent: spent)
            let old = coins - spent + (0...min(40, state.level)).reduce(0) { $0 + Rules.coins(level: $1) }
            var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
            var rewards = try #require(json["rewards"] as? [String: Any])
            rewards["isExact"] = nil
            json["rewards"] = rewards
            var loaded = try JSONDecoder().decode(CoachState.self, from: JSONSerialization.data(withJSONObject: json))
            #expect(loaded.rewards?.isExact == nil)
            loaded.advance(to: at(10, 13))
            #expect(loaded.coins >= old && loaded.coins <= old + 780, "\(experience)")
            let now = loaded.coins
            loaded.advance(to: at(10, 14))
            #expect(loaded.coins == now, "only once")
        }
        // Whoever has some left from before gives them for the last costume.
        var state = freshState()
        state.rewards = Rewards(experience: 3_900, coins: 300)
        for costume in Costume.allCases { state.buy(costume, now: at(10, 12).date) }
        #expect(state.costumes.count == 20 && state.coins == 0)
    }

    /// Promised to everyone who gets to the end, with or without challenges.
    @Test func theWholePathPaysForTheWholeWardrobe() {
        var state = freshState()
        state.rewards = Rewards(experience: (Rules.pathEnd - 1) * 100)
        #expect(state.level == Rules.pathEnd)
        #expect(state.coins == Costume.allCases.reduce(0) { $0 + $1.rank.price })
        for costume in Costume.allCases { state.buy(costume, now: at(10, 12).date) }
        #expect(state.costumes.count == Costume.allCases.count && state.coins == 0)
        // Every place, rank and title is on the path.
        #expect(Place.allCases.allSatisfy { state.has($0) } && Rank.allCases.allSatisfy { state.has($0) } && Honor.allCases.allSatisfy { state.has($0) })
    }

    @Test func ranksGetFinerAndEveryCostumeHasOne() {
        #expect(Rank.allCases.map(\.level) == [1, 10, 20, 30, 40])
        let prices = Rank.allCases.map(\.price)
        #expect(prices == prices.sorted())
        let sorted = Rank.allCases.flatMap(\.costumes)
        #expect(sorted == Costume.allCases)
    }

    @Test func leavingKeepsWhatWasEarnedAndNoDayCountsTwice() {
        var state = freshState()
        state.settings.freeMinutes = 120
        state.startWeek(.fewer, now: at(10, 12))
        state.leaveWeek(now: at(13, 12))
        #expect(state.experience == 60 && state.coins == 12)
        #expect(state.runningWeek == nil && state.finishedWeek == nil)
        #expect(state.visitors.isEmpty)
        // One challenge a week.
        #expect(state.daysUntilNextWeek == 4)
        state.startWeek(.fewer, isHard: true, now: at(16, 12))
        #expect(state.runningWeek == nil && state.daysUntilNextWeek == 1)
        state.startWeek(.fewer, isHard: true, now: at(17, 12))
        #expect(state.week?.days.isEmpty == true && state.countsToday)
        state.advance(to: at(24, 12))
        #expect(state.experience == 60 + 30 * CoachState.fullWeek)
        #expect(state.finishedWeek?.coins == 6 * CoachState.fullWeek)
        state.leaveWeek(now: at(24, 13))
        #expect(state.finishedWeek != nil, "a finished one cannot be left")
    }

    @Test func aHardWeekAsksForMoreAndPaysMore() {
        for free in [60, 120, 420] {
            var easy = freshState()
            easy.settings.freeMinutes = free
            var hard = easy
            let some = easy.nextGoal(isHard: false), more = easy.nextGoal(isHard: true)
            #expect(more.minutes < some.minutes && more.passes < some.passes && more.evening > some.evening)
            easy.startWeek(.fewer, now: at(10, 12))
            hard.startWeek(.fewer, isHard: true, now: at(10, 12))
            easy.advance(to: at(17, 12))
            hard.advance(to: at(17, 12))
            #expect(hard.experience > easy.experience && hard.experience <= easy.experience * 3 / 2)
            #expect(easy.finishedWeek?.coins == easy.experience / 5 && hard.finishedWeek?.coins == hard.experience / 5)
            #expect(hard.coins > easy.coins)
        }
    }

    @Test func aTitleComesEveryTenLevels() {
        var state = freshState()
        #expect(Honor.allCases.map(\.level) == [10, 20, 30, 40])
        state.rewards = Rewards(experience: 899)
        #expect(state.title == nil && state.newTitle == nil)
        state.rewards?.experience = 900
        #expect(state.title == .bronze && state.newTitle == .bronze)
        state.seePath()
        #expect(state.title == .bronze && state.newTitle == nil)
        state.rewards?.experience = 1_899
        #expect(state.newTitle == nil)
        state.rewards?.experience = 3_900
        #expect(state.title == .diamond && state.newTitle == .diamond)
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
