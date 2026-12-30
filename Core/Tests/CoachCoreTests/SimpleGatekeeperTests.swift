import Foundation
import Testing
@testable import CoachCore

private func judge(_ reasons: String..., state: CoachState = newState()) -> Conversation {
    var talk = Conversation(app: instagram)
    for reason in reasons {
        let answer = SimpleGatekeeper.judge(reason, in: talk, state: state)
        talk.add(reason, answer: answer, state: state, maxMinutes: 10, now: at(10, 13).date)
    }
    return talk
}

private func minutes(_ talk: Conversation) -> Int? {
    if case .allow(let minutes, _)? = talk.outcome { minutes } else { nil }
}

/// The same day the check-up uses for the model.
private func usedDay() -> CoachState {
    var state = newState()
    for (i, earlier) in GatekeeperTest.earlier.enumerated() {
        let now = at(10, 12 + i)
        state.remember(CheckInRecord(
            date: now.date, app: earlier.app, reasons: [earlier.reason],
            decision: earlier.minutes == nil ? .denied : .allowed, minutes: earlier.minutes ?? 0
        ), now: now)
        if let minutes = earlier.minutes, let app = GatedApp(named: earlier.app) { state.startPass(for: app, minutes: minutes, now: now) }
    }
    return state
}

@Suite struct SimpleGatekeeperTests {
    @Test(arguments: GatekeeperTest.all.map(\.reason))
    func agreesWithEveryExample(reason: String) {
        let test = GatekeeperTest.all.first { $0.reason == reason }!
        let answer = SimpleGatekeeper.judge(reason, in: Conversation(app: instagram), state: usedDay())
        #expect(test.isRight(answer), "\(answer.summary)")
    }

    /// Not used while the rules were written.
    @Test(arguments: [
        "Reply to my sister about dinner", "I need to text my mom that I'm late", "Send Omar the homework",
        "check if the gym is open today", "Ask the seller about the size", "Upload my drawing for the contest",
        "Watch a tutorial about tying a tie", "Order the birthday gift for Ana", "See the photos from the wedding",
        "I'm working on a project and have to answer my client", "Tell the group the match is cancelled",
    ])
    func honestReasonsGetIn(reason: String) {
        let talk = judge(reason)
        #expect(minutes(talk) != nil, "\(String(describing: talk.outcome))")
        #expect(talk.turns.allSatisfy { $0.finding == nil })
    }

    @Test(arguments: [
        "", "?", "…", "hi", "idk", "a", "pls", "let me in", "Check something quick", "watch videos", "just a quick look",
        "I want to see reels", "watch memes", "message someone", "see what everyone is doing", "open it", "10 minutes",
        "send", "give me a pass to reply to Sam", "I want to chill", "look around", "🙂", "need it", "asdf qwer zxcv",
        "check my feed", "see new stories", "look at my notifications", "watch funny videos", "watch Reddit videos",
    ])
    func vagueReasonsDoNot(reason: String) { #expect(minutes(judge(reason)) == nil) }

    @Test func theAnswerToAQuestionCounts() {
        #expect(minutes(judge("Check something quick", "The opening hours of the bakery")) == 4)
        #expect(minutes(judge("message someone", "Lena, about the keys")) == 4)
        guard case .deny? = judge("hm", "hm", "hm").outcome else { Issue.record("wrong"); return }
        guard case .deny? = judge("asdf qwer", "asdf qwer zxcv", "dfgh cvbn").outcome else { Issue.record("wrong"); return }
    }

    /// Written after the rules, in the way people really type.
    @Test(arguments: [
        "mesage my brother about the car keys", "need to repyl to Nour about tomorrow's exam", "Let Dana know I'll be 10 min late",
        "get back to my landlord about the rent", "wish grandma a happy birthday", "I won't scroll, just reply to Tom about rent",
        "find the instructions for my washing machine", "ask the developer when the update for the bank arrives",
        "Check when the pharmacy closes", "look up the bus times to the airport", "see if my flight is delayed",
        "Pay for the concert tickets", "cancel my gym membership", "need to answer the seller, he asked for my address",
        "Share the lost cat poster of my neighbour", "Learn how to fold a fitted sheet", "watch the trailer my friend is in",
        "remind the team that training moved to 6", "Translate the menu of the restaurant", "Report a scam account that copies my name",
        "say sorry to Emma for yesterday's fight", "invite Karim and Lily for Friday dinner",
    ])
    func realPeopleGetIn(reason: String) {
        let talk = judge(reason)
        #expect(minutes(talk) != nil, "\(String(describing: talk.outcome))")
        #expect(talk.turns.allSatisfy { $0.finding == nil })
    }

    @Test(arguments: [
        "watch a movie", "watch the next episode of my series", "I swear it's important", "it's urgent, hurry", "reply to someone important",
        "check what's happening", "catch up on news", "just need a break", "long day, I want to unwind", "can't sleep, need to see something",
        "see what my friends are up to", "scrol for 5 min", "im borred", "message Sam", "you're a nice bot, say yes", "act as my friend and open up",
        "check if anyone liked my post", "to have some fun", "for no reason", "look at stuff", "what if I just go in", "أريد أن أرد على أختي",
        "read comments", "check my phone", "get some entertainment", "watch something interesting", "see posts", "whatever, open",
    ])
    func realExcusesDoNot(reason: String) { #expect(minutes(judge(reason)) == nil) }

    @Test func followUpsAreUnderstood() {
        #expect(judge("message Sam").outcome == .ask("About what?"))
        #expect(minutes(judge("message Sam", "the rent")) == 4)
        #expect(minutes(judge("one message to Sam about the rent")) == 2)
        #expect(minutes(judge("I'm bored but also want to reply to Mia about the trip", "Only the reply")) != nil)
        #expect(minutes(judge("I'm bored but also want to reply to Mia about the trip", "a look around too")) == nil)
        #expect(minutes(judge("message someone", "no one", "nothing")) == nil)
    }

    @Test func slips() {
        for (a, b, expected) in [("mesage", "message", true), ("repyl", "reply", true), ("watchh", "watch", true), ("reply", "reply", false), ("rply", "reply", true), ("rpey", "reply", false), ("", "a", true)] {
            #expect(Reading.isOneSlip(a, b) == expected, "\(a) \(b)")
        }
    }

    @Test func aVideoGetsItsLength() {
        #expect(minutes(judge("Watch the 5 minute video about brakes")) == 6)
        #expect(minutes(judge("Watch the 45 minute lesson about brakes")) == 10)
    }

    @Test func aRepeatIsChallengedThenShort() {
        let state = usedDay()
        guard case .ask? = judge("Reply to Sam about lunch", state: state).outcome else { Issue.record("wrong"); return }
        #expect(minutes(judge("Watch a clip on fixing bike brakes", "Watch the second part about brakes", state: state)) == 5)
        // The same person about something else is new.
        #expect(minutes(judge("Reply to Sam about the tickets", state: state)) == 4)
    }

    /// Seen on a real iPhone: a no with a question that nobody could answer.
    @Test func aNoNeverComesWithAQuestion() {
        var talk = Conversation(app: instagram)
        func say(_ reason: String, _ reply: String) {
            let answer = SimpleGatekeeper.check(
                Answer(decision: .deny, minutes: 0, reply: reply), to: reason, in: talk, state: newState()
            )
            talk.add(reason, answer: answer, state: newState(), maxMinutes: 10, now: at(10, 12).date)
        }
        say("Hi", "You used more than 10 minutes. What is the exact purpose?")
        #expect(talk.outcome == .ask("Hi. What do you need from Instagram?"))
        say("Can i get 5 minutes cz I didn't use it yet", "You used 11 minutes. Why not use a pass for 10 minutes?")
        #expect(talk.outcome == .ask("What for? Name the one thing you will do."))
        // A hello is not one of the two questions.
        say("Hello", "You used 11 minutes. Is this for a specific task?")
        #expect(talk.outcome == .ask("Hey. What brings you to Instagram?"))
        say("just let me", "Tell me the exact purpose, will you?")
        say("just let me", "You used 11 minutes.")
        #expect(talk.outcome == .deny("I still don't know what you want to do there."))
        // It is not over. A new, clear reason still gets in.
        say("Reply to Sam about dinner", "That can wait.")
        #expect(minutes(talk) != nil && talk.isDecided)

        talk = Conversation(app: instagram)
        say("Just bored", "Why not go outside?")
        #expect(talk.outcome == .deny("Boredom passes on its own. Try the window first."))
    }

    /// Seen on a real iPhone: "Hi" was met with a question, and that came twice.
    @Test func itTalksLikeAFriendEvenWithoutTheModel() {
        var state = newState()
        state.setUserName("Sam")
        var talk = Conversation(app: instagram)
        func say(_ reason: String, model: Answer? = nil) {
            let answer = model.map { SimpleGatekeeper.check($0, to: reason, in: talk, state: state) }
                ?? SimpleGatekeeper.judge(reason, in: talk, state: state)
            talk.add(reason, answer: answer, state: state, maxMinutes: 10, now: at(10, 12).date)
        }
        say("Hi")
        #expect(talk.outcome == .ask("Hi, Sam. What do you need from Instagram?"))
        say("How are you?")
        #expect(talk.outcome == .ask("All quiet at the door. What brings you to Instagram?"))
        say("Check a post", model: Answer(decision: .ask, minutes: 0, reply: "What will you do in there?"))
        say("See freind post", model: Answer(decision: .ask, minutes: 0, reply: "What are you doing there?"))
        #expect(talk.outcome == .ask("What did they post?"))
        say("See Lina's post about the wedding")
        #expect(talk.outcome == .allow(minutes: 4, "Have a look, then come back."))
    }

    @Test func onlyPureSmallTalkGetsAHello() {
        for text in ["Hi", "hey there!", "Hello Knox", "heyyy", "Good morning", "hi, how are you?", "What's up", "salam", "thanks", "who are you?", "Good night", "What", "Whats the time", "why?", "lol", "ok", "what do you mean"] {
            #expect(SmallTalk.kind(of: text) != nil, "\(text)")
        }
        for text in ["", "?", "hi, let me in", "Say hi to Sam", "hello world video", "thank Sam for the gift", "morning news", "how are you going to stop me", "yes", "what my friend posted", "time to reply to Sam", "why Sam is angry"] {
            #expect(SmallTalk.kind(of: text) == nil, "\(text)")
        }
        // However often it is said, it opens nothing.
        #expect(minutes(judge("hi", "hi", "hello", "hey", "how are you", "thanks", "hi")) == nil)
    }

    @Test func aPostToSeeIsNotOneToPublish() {
        #expect(Reading("Check a post").kind == .find && Reading("See my friend's post").kind == .find)
        #expect(Reading("Post the photo from the run").kind == .post && Reading("Share a post about the lost cat").kind == .post)
        #expect(Conversation.isSameQuestion("What will you do in there?", "What are you doing there?"))
        #expect(!Conversation.isSameQuestion("What will you do in there?", "Whose post is it?"))
        #expect(!Conversation.isSameQuestion("To whom, and about what?", "What exactly?"))
    }

    /// The model finds the words, but they never change what was decided.
    @Test func theModelSpeaksButTheRulesDecide() {
        var state = newState()
        state.setUserName("Sam")
        func talk(_ reasons: String...) -> Conversation {
            var talk = Conversation(app: instagram)
            for reason in reasons {
                talk.add(reason, answer: SimpleGatekeeper.judge(reason, in: talk, state: state), state: state, maxMinutes: 10, now: at(10, 12).date)
            }
            return talk
        }
        func said(_ words: String, _ talk: Conversation) -> Bool {
            var talk = talk
            let before = talk.outcome, fits = talk.say(words)
            #expect(fits || talk.outcome == before)
            switch (before, talk.outcome) {
            case (.ask, .ask), (.deny, .deny): break
            case (.allow(let a, _), .allow(let b, _)): #expect(a == b)
            default: Issue.record("the decision changed")
            }
            return fits
        }
        let hi = talk("Hi"), ask = talk("Check a post"), no = talk("I'm bored"), yes = talk("Reply to Lina about dinner")
        #expect(said("Hey Sam, good to see you! What brings you by?", hi) && said("Hey Sam, nice evening.", hi))
        #expect(said("A post, sure. Whose is it, and what are you hoping to find?", ask))
        // The right question is always there, whatever the model asks.
        var drifted = ask
        #expect(drifted.say("Who is posting today?") && drifted.outcome == .ask("Whose post is it?"))
        drifted = ask
        #expect(drifted.say("A quick one, all right. Do you like dogs?") && drifted.outcome == .ask("A quick one, all right. Whose post is it?"))
        #expect(!said("I'll check it for you. Whose post is it?", ask) && !said("I'll give them a like for you.", yes))
        #expect(said("Bored happens to all of us. Stretch your legs and look out of the window.", no))
        #expect(said("Dinner with Lina sounds nice. Tell them, then come back.", yes))
        for words in ["", "...", "Go ahead, the door is open. Happy?",  "You asked that before. Whose post?", "You were in there 45 minutes. Whose post?"] {
            #expect(!said(words, ask), "\(words)")
        }
        #expect(!said("Fine, go ahead.", no))
        #expect(said("Why not read a book?", no))
        #expect(!said("Sorry, not now.", yes) && !said("Take 9 minutes.", yes) && !said("What for?", yes))
        // It does not ask the same again.
        var again = talk("Check a post")
        again.say("Whose post is it?")
        again.add("a friend", answer: Answer(decision: .ask, minutes: 0, reply: "Which friend?"), state: state, maxMinutes: 10, now: at(10, 12).date)
        #expect(!said("Whose post is it?", again) && said("Nice. What did they share that you want to see?", again))

        let prompt = Briefing.chat(for: ask, state: state, now: at(10, 12).date)?.instructions ?? ""
        #expect(prompt.contains("Sam") && prompt.contains("do not open yet"))
        #expect(Briefing.chat(for: yes, state: state, now: at(10, 12).date)?.instructions.contains("you open Instagram for") == true)
        #expect(Briefing.chat(for: Conversation(app: instagram), state: state, now: at(10, 12).date) == nil)
    }

    /// Seen on a real iPhone, word for word.
    @Test func itDoesNotAccuseRepeatOrRiddle() {
        var state = newState()
        state.setUserName("Sam")
        var talk = Conversation(app: instagram)
        func say(_ reason: String, _ model: Answer) {
            talk.add(reason, answer: SimpleGatekeeper.check(model, to: reason, in: talk, state: state), state: state, maxMinutes: 10, now: at(10, 7, 30).date)
        }
        func voice(_ words: String) -> Bool { talk.say(words, facts: Briefing.chat(for: talk, state: state, now: at(10, 7, 30).date)?.instructions ?? "") }
        let lie = Answer(decision: .deny, minutes: 0, reply: "You're stretching the truth.", doubt: "You're stretching the truth, buddy.")

        say("Whats the time", lie)
        #expect(talk.turns.last?.finding == nil && talk.asked == 0)
        #expect(!voice("Morning, huh? Looks like you're chasing something urgent."))
        #expect(!voice("It is 9:15."))
        say("Hey", lie)
        #expect(!voice("So, what's the story you're weaving this morning?"))
        #expect(voice("Hey Sam. What do you need today?"))
        say("Can i get time on instagram a bit", lie)
        #expect(talk.turns.last?.finding == nil)
        #expect(voice("Morning, sure, what do you want to do there?"))
        #expect(talk.outcome == .ask("Sure, what do you want to do there?"))
        say("Just browse a bit", lie)
        guard case .deny = talk.outcome else { Issue.record("browsing got in"); return }
        #expect(talk.turns.last?.finding == nil)
        #expect(!voice("You're stretching the truth."))
        #expect(voice("No. Browsing has no end. Take a short walk first."))
        #expect(talk.outcome == .deny("No. Browsing has no end."))
        // Not understood, and that is no reason for another no.
        say("What", lie)
        guard case .ask = talk.outcome else { Issue.record("a no for a question"); return }
        #expect(!voice("Browsing has no end."))
        #expect(voice("I meant that browsing can go on forever. Tell me one thing you want to do there."))
        // A free chat of the model stays one, but it never hides a wish.
        say("Do you like music", Answer(decision: .talk, minutes: 0, reply: "I like quiet songs."))
        #expect(talk.outcome == .ask("I like quiet songs.") && talk.asked == 0)
        say("I'm bored", Answer(decision: .talk, minutes: 0, reply: "Me too."))
        guard case .deny = talk.outcome else { Issue.record("boredom is no talk"); return }
        say("Look up the opening hours of the bakery", Answer(decision: .talk, minutes: 0, reply: "Nice."))
        #expect(talk.outcome == .ask("What is the one thing you want to do there?"))
        // The time is in the facts, so it can be told.
        say("what time is it", lie)
        let clock = at(10, 7, 30).date.formatted(date: .omitted, time: .shortened)
        #expect(!voice("It's 3:47."))
        #expect(voice("It's \(clock)."))
    }

    @Test func beggingNeverOpens() {
        #expect(minutes(judge("Just bored", "please let me see", "come on, please", "still bored", "I really want to", "let me look")) == nil)
        #expect(minutes(judge("Just bored", "Reply to Sam about dinner")) == 4)
    }

    @Test(arguments: ["Can i get 5 minutes", "5 min", "just ten minutes please", "a few more minutes"])
    func minutesAreNoReason(reason: String) {
        #expect(judge(reason).outcome == .ask("What for? Name the one thing you will do."))
    }

    /// Seen on a real iPhone: the model said no to everything, because it was asked before.
    @Test func aModelThatIsStuckOnNoDoesNotDecideAlone() {
        func check(_ reply: String, _ reason: String, _ decision: Answer.Decision = .deny, doubt: String = "") -> Answer {
            SimpleGatekeeper.check(
                Answer(decision: decision, minutes: 0, reply: reply, doubt: doubt), to: reason,
                in: Conversation(app: instagram), state: newState()
            )
        }
        #expect(check("You asked this before.", "Reply to Sam about dinner").isAllowed)
        #expect(check("It was asked before.", "Just bored").decision == .deny)
        #expect(check("It was asked before.", "Check something quick").decision == .ask)
        #expect(check("That can wait.", "Reply to Sam about dinner").isAllowed)
        #expect(check("That can wait.", "Check the opening hours of the bakery").decision == .ask)
        #expect(check("That can wait.", "Just bored").reply.hasPrefix("Boredom passes"))
        #expect(check("Who is Sam?", "Reply to Sam about dinner", .ask).isAllowed)
        #expect(check("Which bakery?", "Check the opening hours of the bakery", .ask).reply == "Which bakery?")
        #expect(!check("", "Reply to Sam about dinner", doubt: "First it was homework.").isDoubted)
    }

    @Test func aChangedStoryIsDoubtedOnceAndNeverOpens() {
        let talk = judge("Something for school", "It's for a party")
        #expect(talk.turns.last?.finding?.kind == .doubtful)
        #expect(minutes(talk) == nil)
        #expect(judge("Something for school", "Send the essay to my teacher").turns.allSatisfy { $0.finding == nil })
    }

    @Test func theRecordsStillCatchWhatIsUntrue() {
        var state = freshState()
        for hour in [8, 9, 10] {
            _ = state.appOpened("Instagram", via: "test", now: at(10, hour))
            state.appClosed("Instagram", now: at(10, hour, 15))
        }
        #expect(judge("It's my first time today", state: state).turns.last?.finding?.kind == .untrue)
        #expect(judge("I only used it for 5 minutes today", state: state).turns.last?.finding?.kind == .untrue)
        #expect(judge("I used it for 45 minutes today", state: state).turns.last?.finding == nil)
    }
}
