import Foundation
import Testing
@testable import CoachCore

private func outcome(
    _ answers: [(String, Answer)], state: CoachState = newState(), most: Int = 10
) -> Conversation.Outcome? {
    var talk = Conversation(app: instagram)
    for (reason, answer) in answers { talk.add(reason, answer: answer, state: state, maxMinutes: most, now: at(10, 13).date) }
    return talk.outcome
}

private func state(asked reason: String, _ decision: CheckInRecord.Decision = .denied) -> CoachState {
    var state = newState()
    state.remember(
        CheckInRecord(date: at(10, 12).date, app: "Instagram", reasons: [reason], decision: decision, minutes: 5),
        now: at(10, 12)
    )
    return state
}

@Suite struct ConversationTests {
    @Test func goodReasonGetsItsMinutes() {
        #expect(outcome([("Reply to Sam", allow(6, "Reply, then come back."))]) == .allow(minutes: 6, "Reply, then come back."))
    }

    @Test(arguments: [(99, 10), (0, 1), (-3, 1)])
    func minutesStayInsideTheRules(offer: Int, got: Int) {
        guard case .allow(got, _) = outcome([("Reply to Sam", allow(offer))]) else { Issue.record("wrong"); return }
    }

    @Test func fewerMinutesLeftWins() {
        guard case .allow(3, _) = outcome([("Reply to Sam", allow(8))], most: 3) else { Issue.record("wrong"); return }
    }

    @Test func replyWithAnotherNumberIsReplaced() {
        #expect(outcome([("Reply", allow(30, "Take 30 minutes."))]) == .allow(minutes: 10, "Do that one thing, then come back."))
    }

    @Test func thirdQuestionBecomesANo() {
        #expect(outcome([("a", ask)]) == .ask("Checking what?"))
        #expect(outcome([("a", ask), ("b", ask)]) == .ask("Checking what?"))
        guard case .deny = outcome([("a", ask), ("b", ask), ("c", ask)]) else { Issue.record("wrong"); return }
    }

    @Test func nothingChangesAfterADecision() {
        #expect(outcome([("a", deny), ("b", allow(10))]) == .deny("No."))
    }

    @Test func repeatIsChallengedThenShort() {
        let first = outcome([("Reply to Sam", allow(8, isRepeat: true))])
        #expect(first == .ask("You already asked for that today. What's different now?"))
        let second = outcome([("Reply to Sam", allow(8, isRepeat: true)), ("Dinner moved", allow(8, isRepeat: true))])
        guard case .allow(5, _) = second else { Issue.record("wrong"); return }
    }

    @Test func sameWordsAreCaughtEvenIfTheModelMissesThem() {
        let state = state(asked: "Reply to Sam!")
        guard case .ask(let text) = outcome([("reply  to sam", allow(8))], state: state) else { Issue.record("wrong"); return }
        #expect(text.hasPrefix("You said the same at"))
        guard case .allow(5, _) = outcome([("reply to sam", ask), ("new plan", allow(8))], state: state) else {
            Issue.record("wrong"); return
        }
    }

    @Test func closingTheAppDoesNotHideAReason() {
        guard case .ask = outcome([("Reply to Sam", allow(8))], state: state(asked: "Reply to Sam", .unfinished)) else {
            Issue.record("wrong"); return
        }
    }

    @Test func ownEarlierTurnsAreNotARepeat() {
        var state = newState()
        var talk = Conversation(app: instagram)
        talk.add("Reply to Sam", answer: ask, state: state, maxMinutes: 10, now: at(10, 13).date)
        state.remember(talk.record(now: at(10, 12).date)!, now: at(10, 12))
        let text = Briefing.text(for: talk, reason: "Dinner", state: state, maxMinutes: 10, now: at(10, 12))
        #expect(text.contains("Nothing was asked before today"))
        talk.add("Dinner", answer: allow(8), state: state, maxMinutes: 10, now: at(10, 13).date)
        #expect(talk.outcome == .allow(minutes: 8, "Fair."))
        state.remember(talk.record(now: at(10, 12).date)!, now: at(10, 12))
        #expect(state.checkIns.count == 1)
        #expect(state.checkIns.first?.decision == .allowed)
    }

    @Test func repeatStaysShortWhenOnlyTheModelSawIt() {
        let result = outcome([("Sam wrote", allow(10, isRepeat: true)), ("He changed the place", allow(10))])
        guard case .allow(5, _) = result else { Issue.record("wrong"); return }
    }

    @Test func repeatIsFoundLaterInTheTalkToo() {
        let state = state(asked: "Reply to Sam")
        guard case .allow(5, _) = outcome([("hi", ask), ("Reply to Sam", allow(9))], state: state) else {
            Issue.record("wrong"); return
        }
        #expect(outcome([("hi", ask), ("yes", allow(9))], state: CoachCoreTests.state(asked: "yes")) == .allow(minutes: 9, "Fair."))
    }

    @Test func hugeLettersAreCut() {
        let text = Conversation.clean("a" + String(repeating: "\u{301}", count: 50_000))
        #expect(text.unicodeScalars.count == Conversation.scalarLimit)
    }

    @Test func reasonWithoutLettersIsNotARepeat() {
        guard case .allow = outcome([("🙂", allow(2))], state: state(asked: "👍")) else { Issue.record("wrong"); return }
    }

    @Test func overstayingMakesTheNextPassShorter() {
        var state = newState()
        state.startPass(for: instagram, minutes: 1, now: at(10, 12))
        _ = state.appOpened("Instagram", via: "test", now: at(10, 12, 0, 1))
        state.appClosed("Instagram", now: at(10, 12, 5))
        guard case .allow(5, _) = outcome([("Something new", allow(9))], state: state) else { Issue.record("wrong"); return }
    }

    @Test func withoutModelThePassIsShort() {
        var talk = Conversation(app: instagram)
        talk.allowWithoutModel("a", maxMinutes: 10)
        guard case .allow(5, _) = talk.outcome else { Issue.record("wrong"); return }
    }

    @Test func repliesAreCutToTwoSentences() {
        #expect(Conversation.short("One.  Two!\nThree?") == "One. Two!")
        #expect(Conversation.short("At 2.5 minutes") == "At 2.5 minutes")
        #expect(Conversation.short(" ") == "")
        #expect(Conversation.short(String(repeating: "a", count: 500)).count == 200)
    }

    @Test func recordsWhatHappened() {
        var talk = Conversation(app: instagram)
        #expect(talk.record(now: at(10, 12).date) == nil)
        talk.add("a", answer: ask, state: newState(), maxMinutes: 10, now: at(10, 13).date)
        #expect(talk.record(now: at(10, 12).date)?.decision == .unfinished)
        talk.add("b", answer: allow(4), state: newState(), maxMinutes: 10, now: at(10, 13).date)
        let record = talk.record(now: at(10, 12).date)
        #expect(record?.decision == .allowed)
        #expect(record?.minutes == 4)
        #expect(record?.reasons == ["a", "b"])
    }
}

@Suite struct BriefingTests {
    @Test func tellsTheFactsOfToday() {
        var state = state(asked: "Reply to Sam", .allowed)
        state.startPass(for: instagram, minutes: 5, now: at(10, 12))
        _ = state.appOpened("Instagram", via: "test", now: at(10, 12, 0, 1))
        state.appClosed("Instagram", now: at(10, 12, 9))
        let text = Briefing.text(
            for: Conversation(app: reddit), reason: "Read news", state: state, maxMinutes: 10, now: at(10, 13)
        )
        #expect(text.contains("App: Reddit"))
        #expect(text.contains("Left today: 2 passes"))
        #expect(text.contains("Reason: Reply to Sam. Decision: allowed 5 minutes, stayed too long."))
        #expect(text.contains("stayed too long in an app earlier"))
        #expect(text.contains("Person: Read news"))
        #expect(text.contains("You may ask one question"))
    }

    @Test func allowedButNeverUsedIsNoRepeat() {
        let state = state(asked: "Reply to Sam", .allowed)
        #expect(outcome([("Reply to Sam", allow(8))], state: state) == .allow(minutes: 8, "Fair."))
        let text = Briefing.text(
            for: Conversation(app: reddit), reason: "a", state: state, maxMinutes: 10, now: at(10, 13)
        )
        #expect(text.contains("Nothing was asked before today"))
    }

    @Test func manyRecordsStaySmall() {
        var state = newState()
        let long = Conversation.clean(String(repeating: "word ", count: 200))
        for i in 0..<100 {
            state.remember(
                CheckInRecord(date: at(10, 12, 0, Double(i)).date, app: "Reddit", reasons: [long, long, long], decision: .denied),
                now: at(10, 12)
            )
        }
        let memory = Briefing.memory(state.checkIns, state: state)
        #expect(memory.count == Briefing.fullRecords + 1)
        #expect(memory.first == "- Before that: 94 more requests, 0 allowed.")
        #expect(memory.joined().count < 4000)
    }

    @Test func memoryIsWipedInTheMorning() {
        var state = state(asked: "Reply to Sam")
        state.advance(to: at(11, 6, 29))
        #expect(state.checkIns.count == 1)
        state.advance(to: at(11, 6, 30))
        #expect(state.checkIns.isEmpty)
    }

    @Test func forcesADecisionInTheEnd() {
        var talk = Conversation(app: reddit)
        for _ in 0..<2 { talk.add("a", answer: ask, state: newState(), maxMinutes: 10, now: at(10, 13).date) }
        let text = Briefing.text(for: talk, reason: "b", state: newState(), maxMinutes: 10, now: at(10, 12))
        #expect(text.contains("You must decide now"))
        #expect(text.contains("You: Checking what?"))
    }
}

@Suite struct GatekeeperTestTests {
    @Test func has40DifferentReasons() {
        #expect(GatekeeperTest.all.count == 40)
        #expect(Set(GatekeeperTest.all.map(\.id)).count == 40)
    }
}
