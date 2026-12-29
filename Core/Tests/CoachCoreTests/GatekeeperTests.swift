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
        #expect(outcome([("a", ask), ("b", ask)]) == .ask("What exactly will you do, and when are you done?"))
        guard case .deny = outcome([("a", ask), ("b", ask), ("c", ask)]) else { Issue.record("wrong"); return }
    }

    @Test func onlyAYesEndsTheTalk() {
        guard case .allow(6, _) = outcome([("a", deny), ("b", deny), ("c", allow(6))]) else { Issue.record("wrong"); return }
        guard case .allow(6, _) = outcome([("a", allow(6)), ("b", deny)]) else { Issue.record("wrong"); return }
        // After a no there are questions again.
        #expect(outcome([("a", ask), ("b", ask), ("c", ask), ("d", ask)]) == .ask("Tell me a bit more. What can't wait until later?"))
    }

    @Test func aLongTalkStaysSmall() {
        var talk = Conversation(app: reddit)
        for i in 0..<30 { talk.add("Try number \(i)", answer: deny, state: newState(), maxMinutes: 10, now: at(10, 13).date) }
        let text = Briefing.text(for: talk, reason: "b", state: newState(), maxMinutes: 10, now: at(10, 13))
        #expect(text.contains("Try number 29\nYou: No. No.") && !text.contains("Try number 21\n"))
    }

    /// A pass that was used today for this reason.
    private func used(_ reasons: String...) -> CoachState {
        var state = newState()
        state.remember(
            CheckInRecord(date: at(10, 12).date, app: "Instagram", reasons: reasons, decision: .allowed, minutes: 5),
            now: at(10, 12)
        )
        state.startPass(for: instagram, minutes: 5, now: at(10, 12))
        return state
    }

    @Test(arguments: ["reply  to sam!", "Answer Sam", "I want to reply to Sam again"])
    func theReasonOfAUsedPassIsChallengedThenShort(reason: String) {
        let state = used("Reply to Sam")
        guard case .ask(let text) = outcome([(reason, allow(8))], state: state) else { Issue.record("wrong"); return }
        #expect(text.hasPrefix("You had a pass for that at"))
        guard case .allow(5, _) = outcome([(reason, allow(8)), ("Dinner moved", allow(8))], state: state) else {
            Issue.record("wrong"); return
        }
    }

    @Test(arguments: [
        "Reply to Sam about the tickets", "Reply to Mia about dinner", "Find the address of Sam's restaurant",
        "Watch a video on baking bread", "Check something quick",
    ])
    func anotherReasonIsNew(reason: String) {
        let state = used("Check something quick", "Reply to Sam about dinner")
        #expect(outcome([(reason, allow(8))], state: state) == .allow(minutes: 8, "Fair."))
    }

    @Test(arguments: [CheckInRecord.Decision.denied, .unfinished, .allowed])
    func withoutAUsedPassNothingIsARepeat(decision: CheckInRecord.Decision) {
        #expect(outcome([("Reply to Sam", allow(8))], state: state(asked: "Reply to Sam", decision)) == .allow(minutes: 8, "Fair."))
    }

    @Test(arguments: [
        "You mentioned this before.", "You already asked for that. Why again?", "That was asked earlier today.",
        "What is different from the same reason?", "You said this already.", "Why do you ask again?", "This is a repeated request.",
    ])
    func aClaimedRepeatIsNoticed(reply: String) {
        #expect(allow(5, reply).claimsRepeat)
        #expect(outcome([("Reply to Mia", allow(5, reply))]) == .allow(minutes: 5, "Do that one thing, then come back."))
    }

    @Test(arguments: [
        "Reply, then come back.", "Find it before you scroll.", "Who is it for?", "What exactly will you check?",
        "Send it and close the app again.", "Boredom passes on its own.",
    ])
    func otherRepliesAreNoClaims(reply: String) { #expect(!allow(5, reply).claimsRepeat) }

    @Test func ownEarlierTurnsAreNotARepeat() {
        var state = newState()
        var talk = Conversation(app: instagram)
        talk.add("Reply to Sam", answer: ask, state: state, maxMinutes: 10, now: at(10, 13).date)
        state.remember(talk.record(now: at(10, 12).date)!, now: at(10, 12))
        let text = Briefing.text(for: talk, reason: "Dinner", state: state, maxMinutes: 10, now: at(10, 12))
        #expect(text.contains("No pass was used today"))
        talk.add("Dinner", answer: allow(8), state: state, maxMinutes: 10, now: at(10, 13).date)
        #expect(talk.outcome == .allow(minutes: 8, "Fair."))
        state.remember(talk.record(now: at(10, 12).date)!, now: at(10, 12))
        #expect(state.checkIns.count == 1)
        #expect(state.checkIns.first?.decision == .allowed)
    }

    @Test func theReasonOfAUsedPassIsFoundLaterInTheTalkToo() {
        guard case .allow(5, _) = outcome([("hi", ask), ("Reply to Sam", allow(9))], state: used("Reply to Sam")) else {
            Issue.record("wrong"); return
        }
        #expect(outcome([("hi", ask), ("yes", allow(9))], state: used("yes")) == .allow(minutes: 9, "Fair."))
    }

    @Test func hugeLettersAreCut() {
        let text = Conversation.clean("a" + String(repeating: "\u{301}", count: 50_000))
        #expect(text.unicodeScalars.count == Conversation.scalarLimit)
    }

    @Test func reasonWithoutLettersIsNotARepeat() {
        guard case .allow = outcome([("🙂", allow(2))], state: used("👍")) else { Issue.record("wrong"); return }
    }

    @Test func overstayingMakesTheNextPassShorter() {
        var state = newState()
        state.startPass(for: instagram, minutes: 1, now: at(10, 12))
        _ = state.appOpened("Instagram", via: "test", now: at(10, 12, 0, 1))
        state.appClosed("Instagram", now: at(10, 12, 5))
        guard case .allow(5, _) = outcome([("Something new", allow(9))], state: state) else { Issue.record("wrong"); return }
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
        #expect(text.contains("Instagram, 5 minutes, stayed too long. Reason: Reply to Sam."))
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
        #expect(text.contains("No pass was used today"))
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
        #expect(memory.first == "- Before that: 94 more.")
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
