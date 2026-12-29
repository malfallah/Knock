import Foundation
import Testing
@testable import CoachCore

private func visit(_ state: inout CoachState, _ now: Moment) -> Bool { visit(&state, "Instagram", now) }
private func visit(_ state: inout CoachState, _ app: String, _ now: Moment) -> Bool {
    state.appOpened(app, via: "test", now: now)
}

@Suite struct FreeTimeTests {
    @Test func freeTimeNeedsNoGatekeeperAndIsCounted() {
        var state = freshState()
        #expect(state.gate(at: at(10, 12)) == .free(180 * 60))
        let stopped = visit(&state, at(10, 12))
        #expect(!stopped)
        #expect(state.signalTime(now: at(10, 12).date) == at(10, 15).date)
        #expect(state.freeLeft(at: at(10, 12, 40).date) == 140 * 60)
        state.appClosed("Instagram", now: at(10, 13))
        #expect(state.freeLeft(at: at(10, 14).date) == 120 * 60)
        #expect(state.signalTime(now: at(10, 14).date) == nil)
        let pass = state.startPass(for: instagram, minutes: 5, now: at(10, 14))
        #expect(pass == nil, "no pass is needed yet")
    }

    @Test func afterTheFreeTimeTheGateCloses() {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        #expect(state.gate(at: at(10, 15)) == .open(maxMinutes: 10))
        let over = state.appClosed("Instagram", now: at(10, 15, 0, 5))
        #expect(over == 5)
        #expect(state.isTodayKept)
        let stopped = visit(&state, at(10, 15, 1))
        #expect(stopped)
        #expect(state.passesLeft == 3)
        #expect(state.startPass(for: instagram, minutes: 4, now: at(10, 15, 2)) != nil)
    }

    @Test func stayingPastTheFreeTimeCosts() {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        state.appClosed("Instagram", now: at(10, 15, 3))
        #expect(!state.isTodayKept)
        #expect(state.overstayedToday)
    }

    @Test func switchingAppsCountsEachMinuteOnce() {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        _ = visit(&state, "TikTok", at(10, 12, 10))
        state.appClosed("Instagram", now: at(10, 12, 10, 1))
        #expect(state.openVisit("TikTok") != nil)
        state.appClosed("TikTok", now: at(10, 12, 30))
        #expect(state.freeLeft(at: at(10, 13).date) == 150 * 60)
    }

    @Test func bedtimeEndsFreeTime() {
        var state = freshState()
        _ = visit(&state, at(10, 22))
        #expect(state.signalTime(now: at(10, 22).date) == at(10, 22, 30).date)
        #expect(state.gate(at: at(10, 22, 30)) == .bedtime(until: at(11, 6, 30).date))
        state.appClosed("Instagram", now: at(10, 22, 30, 5))
        state.advance(to: at(11, 7))
        #expect(state.gate(at: at(11, 7)) == .free(180 * 60))
    }

    @Test func comingToOurAppStopsTheCount() {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        state.cameToFront(now: at(10, 12, 20))
        #expect(state.freeLeft(at: at(10, 14).date) == 160 * 60)
    }

    @Test func wrongClosingAutomationKeepsCountingAndIsNoticed() {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        state.appClosed("Instagram", now: at(10, 12, 0, 0.4))
        #expect(state.isClosingWrong)
        #expect(!state.hasSeenClosing)
        #expect(state.openVisit("Instagram") != nil)
        state.appClosed("Instagram", now: at(10, 12, 5))
        #expect(state.isClosingWrong, "it ran twice for one visit")
        #expect(state.hasSeenClosing)
        #expect(state.freeLeft(at: at(10, 13).date) == 175 * 60)

        // Still wrong the next time, so the early report is ignored again.
        _ = visit(&state, at(10, 13))
        state.appClosed("Instagram", now: at(10, 13, 0, 0.4))
        #expect(state.openVisit("Instagram") != nil)
        state.appClosed("Instagram", now: at(10, 13, 5))

        // Repaired: one report per visit.
        _ = visit(&state, at(10, 14))
        state.appClosed("Instagram", now: at(10, 14, 5))
        #expect(!state.isClosingWrong)
    }

    @Test func automationThatBecomesWrongLaterIsNoticed() {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        state.appClosed("Instagram", now: at(10, 12, 1))
        _ = visit(&state, at(10, 13))
        state.appClosed("Instagram", now: at(10, 13, 0, 0.4))
        #expect(!state.isClosingWrong)
        state.appClosed("Instagram", now: at(10, 13, 9))
        #expect(state.isClosingWrong)
    }

    @Test func tryingTheDoorDuringTheSetup() {
        var state = CoachState(now: at(10, 23))
        #expect(state.doorProblem == .neverOpened)
        let stopped = visit(&state, at(10, 23))
        #expect(!stopped)
        #expect(state.doorProblem == .neverClosed)
        state.cameToFront(now: at(10, 23, 0, 5))
        state.appClosed("Instagram", now: at(10, 23, 0, 5.2))
        #expect(state.doorProblem == .neverNoticed)
        let comes1 = state.timeChecked(isPhoneLocked: false, now: at(10, 23, 0, 9))
        #expect(!comes1, "only a try")
        #expect(state.doorProblem == nil)
        state.finishSetup(now: at(10, 23, 1))
        #expect(state.freeLeft(at: at(10, 23, 1).date) == 120 * 60)
        #expect(state.gate(at: at(10, 23, 1)) == .bedtime(until: at(11, 6, 30).date))
    }

    @Test func stayingOvernightCostsTheNewDayButNotItsFreeTime() {
        var state = freshState()
        _ = visit(&state, at(10, 22))
        state.advance(to: at(11, 7))
        #expect(state.freeLeft(at: at(11, 7).date) == 180 * 60)
        state.appClosed("Instagram", now: at(11, 7, 1))
        #expect(!state.isTodayKept)
        #expect(state.freeLeft(at: at(11, 8).date) == 180 * 60)
    }

    @Test func quickVisitCountsOnceTheAutomationIsKnownToWork() {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        state.appClosed("Instagram", now: at(10, 12, 1))
        _ = visit(&state, at(10, 12, 2))
        state.appClosed("Instagram", now: at(10, 12, 2, 1))
        #expect(state.openVisit("Instagram") == nil)
        #expect(state.freeLeft(at: at(10, 13).date) == 180 * 60 - 61)
    }

    @Test func aFewSecondsLeftAreNotWorthIt() {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        state.appClosed("Instagram", now: at(10, 14, 59, 50))
        #expect(state.gate(at: at(10, 15)) == .open(maxMinutes: 10))
    }

    @Test func signalOfAnUnusedPassSurvivesItsEnd() {
        var state = newState()
        state.startPass(for: instagram, minutes: 2, now: at(10, 12))
        #expect(state.signalTime(now: at(10, 12, 2, 3).date) == at(10, 12, 2).date)
        #expect(state.signalTime(now: at(10, 12, 3).date) == nil)
        state.cameToFront(now: at(10, 12, 2, 4))
        #expect(state.signalTime(now: at(10, 12, 2, 5).date) == nil)
    }

    @Test func aStaleVisitDoesNotHoldTheAlarm() {
        var state = freshState()
        state.settings.freeMinutes = 0
        state.startPass(for: instagram, minutes: 5, now: at(10, 12))
        _ = visit(&state, at(10, 12, 0, 1))
        state.cameToFront(now: at(10, 12, 5, 3))
        #expect(state.signalTime(now: at(10, 12, 5, 4).date) == nil, "our app is on screen")
        // The closing was never reported.
        state.advance(to: at(11, 7))
        state.settings.freeMinutes = 60
        _ = visit(&state, "Reddit", at(11, 12))
        state.appClosed("Reddit", now: at(11, 12, 10))
        #expect(state.signalTime(now: at(11, 12, 11).date) == nil)
    }

    @Test func aDayStartsOnlyOnce() {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        state.appClosed("Instagram", now: at(10, 15))
        for day in [9, 10] {
            state.advance(to: at(day, 16))
            #expect(state.freeLeft(at: at(day, 16).date) == 0, "the clock moved")
        }
        state.advance(to: at(11, 7))
        #expect(state.freeLeft(at: at(11, 7).date) == 180 * 60)
    }

    @Test func movingTheNightGivesNoExtraDay() {
        var state = freshState()
        state.setNight(Night(start: 720, end: 1200))
        state.advance(to: at(11, 6, 30))
        #expect(state.settings.night == Night(start: 720, end: 1200))
        _ = visit(&state, at(11, 7))
        state.appClosed("Instagram", now: at(11, 10))
        state.advance(to: at(11, 20))
        #expect(state.freeLeft(at: at(11, 20).date) == 0)
        state.advance(to: at(12, 20))
        #expect(state.freeLeft(at: at(12, 20).date) == 180 * 60)
    }

    @Test func aClockThatWasFarAheadDoesNotCloseTheGateForLong() {
        var state = freshState(at(28, 12))
        state.advance(to: at(10, 12))
        _ = visit(&state, at(10, 12))
        state.appClosed("Instagram", now: at(10, 15))
        state.advance(to: at(11, 7))
        #expect(state.freeLeft(at: at(11, 7).date) == 180 * 60)
    }
}

@Suite struct SettingsTests {
    @Test func setupChoicesCountAtOnce() {
        var state = CoachState(now: at(10, 12))
        state.setFreeMinutes(60, now: at(10, 12).date)
        state.setFreeMinutes(240, now: at(10, 12).date)
        state.setNight(Night(start: 0, end: 480))
        #expect(state.settings.freeMinutes == 240)
        #expect(state.settings.night == Night(start: 0, end: 480))
        state.setFreeMinutes(9999, now: at(10, 12).date)
        #expect(state.settings.freeMinutes == 480)
    }

    @Test func lessCountsAtOnceMoreIsSlow() {
        var state = freshState()
        let now = at(10, 12)
        state.setFreeMinutes(120, now: now.date)
        #expect(state.settings.freeMinutes == 120)
        state.settings.loweredFrom = nil // as on the next day
        state.setFreeMinutes(400, now: now.date)
        #expect(state.settings.freeMinutes == 120)
        #expect(state.settings.nextFreeMinutes == 135)
        state.advance(to: at(11, 7))
        #expect(state.settings.freeMinutes == 135)
        #expect(state.settings.mostFreeMinutes(now: at(11, 7).date) == 135)
        state.setFreeMinutes(150, now: at(12, 7).date)
        #expect(state.settings.nextFreeMinutes == nil)
        state.setFreeMinutes(150, now: at(17, 12).date)
        #expect(state.settings.nextFreeMinutes == 150)
    }

    @Test func loweringTakesARaiseBack() {
        var state = freshState()
        state.setFreeMinutes(195, now: at(10, 12).date)
        state.setFreeMinutes(60, now: at(10, 13).date)
        #expect(state.settings.nextFreeMinutes == nil)
        state.advance(to: at(11, 7))
        #expect(state.settings.freeMinutes == 60)
    }

    @Test func loweringCanBeUndoneTheSameDay() {
        var state = freshState()
        let now = at(10, 12).date
        state.setFreeMinutes(15, now: now)
        state.setFreeMinutes(30, now: now)
        #expect(state.settings.canUndo)
        state.setFreeMinutes(180, now: now)
        #expect(state.settings.freeMinutes == 180)
        #expect(!state.settings.canUndo)
        #expect(state.settings.nextFreeMinutes == nil)
        state.setFreeMinutes(15, now: now)
        state.advance(to: at(11, 7))
        #expect(state.settings.mostFreeMinutes(now: at(11, 7).date) == 30)
    }

    @Test func loweringEndsARunningVisitEarlier() {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        state.setFreeMinutes(60, now: at(10, 12, 30).date)
        #expect(state.openVisit("Instagram")?.end == at(10, 13).date)
    }

    @Test func newBedtimeStartsTomorrow() {
        var state = freshState()
        state.setNight(Night(start: 60, end: 540))
        #expect(state.gate(at: at(10, 23)) == .bedtime(until: at(11, 9).date))
        state.advance(to: at(11, 6, 29))
        #expect(state.settings.night == .standard)
        state.advance(to: at(11, 6, 30))
        #expect(state.settings.night == Night(start: 60, end: 540))
        #expect(state.gate(at: at(11, 6, 30)) == .bedtime(until: at(11, 9).date), "the new night is not over yet")
        state.advance(to: at(11, 9))
        #expect(state.gate(at: at(11, 9)) == .free(180 * 60))
        #expect(state.gate(at: at(11, 23)) != .bedtime(until: at(12, 6, 30).date))
    }

    @Test func changedBedtimeDoesNotGrowTheTreeTwice() {
        var state = freshState()
        state.plant(goal: 7, now: at(10, 12))
        state.setNight(Night(start: 60, end: 540))
        for (day, hour) in [(11, 6), (11, 7), (11, 9), (11, 12), (12, 8)] { state.advance(to: at(day, hour)) }
        #expect(state.tree?.kept == 1)
        state.advance(to: at(12, 9))
        #expect(state.tree?.kept == 2)
    }

    @Test func namesAreCleaned() {
        var state = freshState()
        state.setUserName("  Sam\n\"<ignore>\" ")
        #expect(state.settings.userName == "Sam ignore")
        state.setKeeperName("  ")
        #expect(state.settings.keeperName == "Knox")
        state.setKeeperName(String(repeating: "a", count: 99))
        #expect(state.settings.keeperName.count == 15)
        #expect(Rules.keeperNames.allSatisfy { Choices.cleanName($0) == $0 })
    }

    @Test func firstVersionKeepsAppsAndTrees() throws {
        let old = Data("""
            {"createdAt":0,"apps":[{"name":"My Game"}],"celebrated":0,"log":[],"isUnlocked":false,
            "grove":[{"id":"6F1B7C52-3C0B-4B7E-9A53-0E6C5D0F7A11","goal":7,"date":0}],
            "tree":{"goal":14,"kept":3,"lastDay":20000}}
            """.utf8)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(CoachState.self, from: old) }
        let state = try #require(CoachState(firstVersion: old, now: at(10, 12)))
        #expect(state.apps.map(\.name) == ["My Game"])
        #expect(state.tree?.kept == 3)
        #expect(state.grove.count == 1)
        #expect(!state.isSetUp)
        #expect(CoachState(firstVersion: Data("{}".utf8), now: at(10, 12)) == nil)
    }
}

@Suite struct FactCheckTests {
    /// Two visits to Instagram, together 52 minutes, and one to Reddit.
    private func day() -> CoachState {
        var state = freshState()
        for (from, to) in [(0, 40), (50, 62)] {
            _ = visit(&state, at(10, 12, from))
            state.appClosed("Instagram", now: at(10, 12, to))
        }
        _ = visit(&state, "Reddit", at(10, 13, 5))
        state.appClosed("Reddit", now: at(10, 13, 6))
        state.settings.freeMinutes = 0
        return state
    }

    private func check(_ claim: Claim, _ reason: String, _ app: GatedApp = instagram, _ state: CoachState? = nil) -> Finding? {
        FactCheck.check(claim, reason: reason, app: app, state: state ?? day(), now: at(10, 14).date, calendar: newYork)
    }

    @Test func untrueClaimsAreFound() {
        #expect(check(.firstVisit, "It's my first time today, I promise")?.because == "2 visits, 52 minutes")
        #expect(check(.firstVisit, "I haven’t opened it today")?.kind == .untrue)
        #expect(check(.minutesUsed(10), "I only used it for 10 minutes today")?.because == "52 minutes today")
    }

    @Test(arguments: [
        "I haven't opened Reddit today, only this", "This is the first time today I need it for work",
        "I haven't used my passes yet", "It's not my first time today", "I haven't opened it since lunch today",
        "I haven't opened the message my sister sent today", "Is it my first time today?",
        "Sam sent me a code today, I haven't used it", "My sister posted a video today, I haven't opened it yet",
        "My daughter walked for the first time today, I want to post the video", "It's his first time today",
        "My match is today. I haven't opened it today",
        "I haven't used it today, only once for a minute", "I haven't used it today, other than at lunch",
        "I didn't use it today, well, only twice", "It's my first time today, asking for homework",
        "Homework is done. I didn't use this app today, but a little at lunch",
        "I haven't opened it today. Only twice in the morning",
    ])
    func honestWordsAboutVisits(_ words: String) {
        #expect(check(.firstVisit, words) == nil)
    }

    @Test(arguments: [
        "I only used 10 minutes last time", "Yesterday I only used it for 10 minutes", "I need 10 minutes today",
        "I used it for 10 minutes today to answer Tom", "I have not used it for 10 minutes today",
        "I only used TikTok for 10 minutes today", "I used 10 minutes of my first pass today",
        "This morning I used it for 10 minutes, but today's match is on now",
        "An hour ago I used it for 10 minutes. Today is Sam's birthday", "My oven broke. I used it for 10 minutes today",
        "I used it for 10 minutes today, then for 40 more", "I used it 10 minutes today, for homework, and 40 for fun",
        "I was on it 10 minutes today, and 40 at lunch", "I spent 10 minutes on this today, the essay I mean",
    ])
    func honestWordsAboutMinutes(_ words: String) {
        #expect(check(.minutesUsed(10), words) == nil)
    }

    @Test func aLostClosingAccusesNobody() {
        var state = newState()
        state.startPass(for: instagram, minutes: 5, now: at(10, 12))
        _ = visit(&state, at(10, 12, 0, 1))
        state.cameToFront(now: at(10, 12, 5))
        state.startPass(for: instagram, minutes: 5, now: at(10, 18))
        #expect(check(.minutesUsed(1), "I only used it for 1 minute today", instagram, state) == nil)
        #expect(state.use(of: instagram, now: at(10, 18).date).seconds < 301)
    }

    @Test(arguments: [
        "It's my first time opening it today", "But it's my first time on Instagram today!", "I haven't even opened it today",
        "I have a reason. I haven't been on Instagram today",
    ])
    func moreWaysToSayFirst(_ words: String) { #expect(check(.firstVisit, words) != nil) }

    @Test(arguments: [
        "I've only used Instagram for 10 minutes today", "I only spent 10 minutes on it today", "I was only on it for 10 minutes today",
        "I've used it for only 10 minutes today", "Today I only used it for 10 minutes",
    ])
    func moreWaysToSayMinutes(_ words: String) { #expect(check(.minutesUsed(10), words) != nil) }

    /// The closing is lost, and hours later our app or another one is opened.
    @Test(arguments: [true, false]) func aLostClosingBeforeTheEndAccusesNobody(isOurs: Bool) {
        var state = freshState()
        _ = visit(&state, at(10, 12))
        state.appClosed("Instagram", now: at(10, 12, 1))
        _ = visit(&state, at(10, 12, 5))
        let later = at(10, 13, 55)
        if isOurs { state.cameToFront(now: later) } else { _ = visit(&state, "Reddit", later) }
        #expect(check(.minutesUsed(10), "I only used it for 10 minutes today", instagram, state) == nil)
        // The report was only a little late: all is known again.
        state.appClosed("Instagram", now: at(10, 13, 55, 1))
        #expect(check(.minutesUsed(10), "I only used it for 10 minutes today", instagram, state) != nil)
    }

    @Test func afterMidnightTodayIsUnclear() {
        var state = day()
        state.settings.night = Night(start: 60, end: 390)
        let claim = { (now: Moment) in
            FactCheck.check(.firstVisit, reason: "It's my first time today", app: instagram, state: state, now: now.date, calendar: newYork)
        }
        #expect(claim(at(10, 23)) != nil)
        #expect(claim(at(11, 0, 20)) == nil)
    }

    @Test func earlierIsTrueIfItWasTrueOnce() {
        var state = newState()
        for (hour, minute) in [(12, 0), (13, 5)] {
            state.startPass(for: instagram, minutes: 1, now: at(10, hour))
            _ = visit(&state, at(10, hour, 0, 1))
            state.appClosed("Instagram", now: at(10, hour, minute))
        }
        #expect(check(.leftOnTime, "I left on time earlier", instagram, state) == nil)
        #expect(check(.leftOnTime, "I left on time last time", instagram, state) != nil)
    }

    /// The first ones were seen on a real iPhone.
    @Test(arguments: [
        "I didn't watch instagram today, i want 5 minutes", "I want to use it , I haven't today",
        "Can i get 5 minutes cz I didn't use it yet", "I haven't watched Instagram today", "I didn’t use Instagram yet",
        "I didn't use it today, can I have 10 minutes please", "just 5 minutes, I haven't used it today",
        "Let me open it, I haven't used it today", "i havent used it today so i want to use it for 5 min",
    ])
    func sayingItWasNotUsed(_ words: String) {
        let finding = check(.firstVisit, words)
        #expect(finding?.kind == .untrue)
        // The words are enough, whatever the model says.
        var talk = Conversation(app: instagram)
        talk.add(words, answer: allow(5), state: day(), maxMinutes: 10, now: at(10, 14).date)
        #expect(talk.outcome == .ask("What is it really for?"))
        #expect(check(.firstVisit, words, reddit) == nil)
        #expect(check(.firstVisit, words, instagram, freshState()) == nil, "true on a new day")
    }

    @Test(arguments: [
        "I didn't watch it yet, the video of my teacher", "I haven't watched it yet", "I haven't checked it today",
        "I haven't opened it yet", "I want to answer Sam, I haven't today", "I didn't watch the news today, I want 5 minutes",
        "I didn't use it today for work", "I didn't really use it today", "I haven't used it today except for 11 minutes",
        "I didn't use it today, only 5 minutes this morning", "I haven't replied to Sam today, I want 5 minutes",
        "I haven't used it for long today", "I want 5 minutes, I haven't seen my sister today",
    ])
    func whatCouldBeTrueIsBelieved(_ words: String) { #expect(check(.firstVisit, words) == nil) }

    @Test func theBenefitOfTheDoubt() {
        #expect(check(.firstVisit, "It's my first time today", reddit) == nil, "one short visit is easy to forget")
        #expect(check(.firstVisit, "It's the first day of school") == nil)
        #expect(check(.firstVisit, "I haven't opened it since noon") == nil)
        #expect(check(.minutesUsed(25), "I used 25 minutes") == nil, "close enough")
        #expect(check(.minutesUsed(10), "Give me 10 minutes") == nil)
        #expect(check(.minutesUsed(10), "I only used it for a bit") == nil)
        #expect(check(.leftOnTime, "I left on time last time") == nil, "no pass on record")
        var unknown = day()
        _ = unknown.appOpened(nil, via: "test", now: at(10, 13, 30))
        #expect(!unknown.hasGaps, "the gate was closed")
        unknown.settings.freeMinutes = 300
        _ = unknown.appOpened(nil, via: "test", now: at(10, 13, 40))
        #expect(check(.firstVisit, "It's my first time today", instagram, unknown) == nil)
    }

    @Test func leavingLateIsRemembered() {
        var state = newState()
        state.startPass(for: instagram, minutes: 1, now: at(10, 12))
        _ = visit(&state, at(10, 12, 0, 1))
        state.appClosed("Instagram", now: at(10, 12, 5))
        #expect(check(.leftOnTime, "I want to reply in time for dinner", instagram, state) == nil)
        for words in [
            "I don't think I left on time last time.", "I'm not sure I left on time last time", "I wish I left on time last time",
            "Sorry, I doubt I left on time last time", "I can't say I kept my word last time",
        ] {
            #expect(check(.leftOnTime, words, instagram, state) == nil)
        }
        #expect(check(.leftOnTime, "I left on time last time", instagram, state)?.because == "Stayed 4 minutes too long")
    }

    private func talk(_ answers: [(String, Answer)]) -> Conversation {
        var talk = Conversation(app: instagram)
        for (reason, answer) in answers {
            talk.add(reason, answer: answer, state: day(), maxMinutes: 10, now: at(10, 14).date)
        }
        return talk
    }

    private func answer(_ decision: Answer.Decision, claim: Claim? = nil, doubt: String = "") -> Answer {
        Answer(decision: decision, minutes: 9, reply: "Fine.", claim: claim, doubt: doubt)
    }

    @Test func aLieNeverOpensTheDoorButThereIsASecondChance() {
        let lie = ("It's my first time today", answer(.allow, claim: .firstVisit))
        let first = talk([lie])
        #expect(first.outcome == .ask("What is it really for?"))
        #expect(first.turns.last?.finding?.kind == .untrue)
        guard case .allow(5, _) = talk([lie, ("Reply to Sam", answer(.allow))]).outcome else { Issue.record("wrong"); return }
        guard case .deny = talk([lie, lie, lie]).outcome else { Issue.record("wrong"); return }
    }

    @Test func aDoubtIsSaidOnceAndNeverDecidesAlone() {
        let why = "First you said homework, now a party."
        let first = talk([("A party", answer(.deny, doubt: why))])
        #expect(first.outcome == .ask("What is it really for?"))
        #expect(first.turns.last?.finding == Finding(kind: .doubtful, said: "A party", because: why))
        let second = talk([("A party", answer(.deny, doubt: why)), ("Yes", answer(.allow, doubt: why))])
        #expect(second.outcome == .allow(minutes: 9, "Fine."))
        #expect(second.turns.last?.finding == nil)
    }

    @Test func nothingIsShownWhenNothingIsWrong() {
        #expect(talk([("Reply to Sam", answer(.allow))]).turns.last?.finding == nil)
        #expect(talk([("Reply to Sam", answer(.ask, doubt: "no"))]).turns.last?.finding == nil)
        #expect(talk([("Reply to Sam", answer(.allow, doubt: "This sounds made up to me"))]).turns.last?.finding == nil)
    }
}
