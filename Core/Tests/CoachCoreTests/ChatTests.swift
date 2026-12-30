import Foundation
import Testing
@testable import CoachCore

/// The chat is a real one: it answers what is said, and only the rules open the door.
@Suite struct ChatTests {
    private let now = at(10, 19, 30)
    private var state: CoachState {
        var state = newState(at(10, 19))
        state.setUserName("Sam")
        return state
    }

    /// Adds a message with what the model decided, as the app does it.
    private func add(_ text: String, _ model: Answer, to talk: inout Conversation) {
        talk.add(text, answer: SimpleGatekeeper.check(model, to: text, in: talk, state: state), state: state, maxMinutes: 10, now: now.date)
    }
    private func say(_ words: String, in talk: inout Conversation) -> Bool {
        talk.say(words, facts: Briefing.chat(for: talk, state: state, now: now.date)?.instructions ?? "")
    }
    private let no = Answer(decision: .deny, minutes: 0, reply: "No.", doubt: "That has nothing to do with it.")

    @Test func theModelGetsTheRealChat() {
        var talk = Conversation(app: instagram)
        #expect(Briefing.chat(for: talk, state: state, now: now.date) == nil)
        add("Hi", no, to: &talk)
        #expect(say("Hi Sam! What do you need today?", in: &talk))
        add("What is the capital of Japan?", no, to: &talk)
        #expect(say("Tokyo.", in: &talk))
        add("Check a post", ask, to: &talk)
        guard let chat = Briefing.chat(for: talk, state: state, now: now.date) else { Issue.record("no chat"); return }
        // Every message on its own side, with the words that were shown.
        #expect(chat.history.map(\.them) == ["Hi", "What is the capital of Japan?"])
        #expect(chat.history.map(\.you) == ["Hi Sam! What do you need today?", "Tokyo."])
        #expect(chat.message == "Check a post")
        for fact in ["It is \(Briefing.clock(now.date))", "2027", "Sam", "Instagram", "Passes left today: 3", "you want to know: Whose post is it?"] {
            #expect(chat.instructions.contains(fact), "\(fact)")
        }
    }

    /// Off the topic is fine, however often, and it never opens the door.
    @Test func anyQuestionIsAnsweredAndNoneIsANo() {
        var talk = Conversation(app: instagram)
        for text in ["What's the capital of Japan?", "tell me a joke", "why is the sky blue", "How many passes do I have left?", "do you like music", "what is 5 plus 7"] {
            add(text, no, to: &talk)
            guard case .ask = talk.outcome else { Issue.record("a no for \(text)"); return }
            #expect(talk.turns.last?.finding == nil && talk.asked == 0, "\(text)")
        }
        #expect(say("That makes 12.", in: &talk))
        add("Just bored", no, to: &talk)
        guard case .deny = talk.outcome else { Issue.record("bored got in"); return }
    }

    @Test(arguments: ["Can I get time on instagram a bit", "I want 5 minutes", "let me in", "Check a post", "see instagram", "could you open it"])
    func aWishIsNoSmallTalk(text: String) { #expect(!SimpleGatekeeper.isQuestion(text, app: instagram)) }

    /// Seen on a real iPhone, word for word: the model called everything unspecific.
    @Test func aLikeForAFriendIsEnough() {
        let stuck = Answer(decision: .deny, minutes: 0, reply: "That isn't a clear, specific goal. What is the clear, specific purpose?")
        var talk = Conversation(app: instagram)
        for (text, words) in [("Hu", "Hi"), ("Hello", "He"), ("Can i open it a bit", "First tell me what for"), ("Just to play", "Playing can wait"), ("Ummm I want to check a post very quickly", "Whose post is it?")] {
            add(text, stuck, to: &talk)
            #expect(talk.turns.last?.words.contains("specific") == false && !talk.isDecided)
            #expect(text == "Hello" || talk.turns.last?.words.hasPrefix(words) == true, "\(text): \(talk.turns.last?.words ?? "")")
            #expect(!say("Checking a post quickly isn't a clear, specific goal. What is the main thing you want to do?", in: &talk))
        }
        add("My friend i want just to give him a like", stuck, to: &talk)
        #expect(talk.outcome == .allow(minutes: 2, "Like it, then come back."))
    }

    @Test(arguments: [
        ["Just give a like on a post", "a friend"], ["Give Lina a like"], ["I want to like my sister's photo"], ["check a post", "my friend's", "a photo of the car"],
        ["see my friend's post", "his new dog"],
    ])
    func aSmallThingGetsIn(texts: [String]) {
        for model in [no, Answer(decision: .ask, minutes: 0, reply: "What is the specific purpose?")].map({ Answer(decision: $0.decision, minutes: 0, reply: $0.reply) }) {
            var talk = Conversation(app: instagram)
            for text in texts {
                #expect(!talk.isDecided)
                add(text, model, to: &talk)
                if !talk.isDecided { add("hi", model, to: &talk) }
            }
            #expect(talk.isDecided || texts.count == 1 && talk.asked < 2, "\(texts): \(talk.outcome as Any)")
        }
    }

    @Test(arguments: ["Just give a like on a post", "like some posts", "I feel like opening it", "give likes to random people", "something like that", "just play", "like"])
    func noLikeWithoutAPost(text: String) {
        #expect(!SimpleGatekeeper.judge(text, in: Conversation(app: instagram), state: state).isAllowed)
    }

    /// The words of the model never promise what the rules did not decide.
    @Test func theWordsCannotOpenTheDoor() {
        var talk = Conversation(app: instagram)
        add("What do you do all day?", no, to: &talk)
        for words in ["Go ahead, the door is open.", "I'll give you 10 minutes.", "You can open it now.", "Sure, I'll let you in.", "You have 7 passes left.", "It's 3:15."] {
            #expect(!say(words, in: &talk), "\(words)")
        }
        #expect(say("I watch this door. You have 3 passes left today, by the way.", in: &talk))
        add("Just bored", no, to: &talk)
        #expect(!say("Fine, go ahead.", in: &talk))
        #expect(say("Being bored passes. Is there one thing you need in there?", in: &talk))
        add("Reply to Lina about dinner", allow(4), to: &talk)
        #expect(!say("Enjoy your 10 minutes.", in: &talk))
        #expect(say("Sure, 4 minutes for Lina. See you after.", in: &talk))
        #expect(talk.isDecided)
    }
}
