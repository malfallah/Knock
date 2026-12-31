import Foundation

/// Decides by fixed rules, for an iPhone without Apple's model or when the
/// model cannot answer. It knows words, not meaning. When unsure, it asks.
public enum SimpleGatekeeper {
    public static func judge(_ reason: String, in talk: Conversation, state: CoachState) -> Answer {
        if let hello = SmallTalk.answer(to: reason, in: talk, state: state) { return hello }
        let said = Reading(reason)
        // What was only talk says nothing about it.
        let recent = talk.sinceLastNo.filter { !$0.isTalk }.map(\.reason)
        let before = recent.map { Reading($0) }
        /// The answer to a question belongs to what was said before it.
        let whole = Reading((recent + [reason]).joined(separator: ". "))
        // Nobody has to tell a secret, but it opens nothing either.
        if reason.lowercased().contains(/\b(private|personal|secret|(none of|not) your (business|concern)|(not|won't|wont|can't|cant) (telling|tell|say)( you)?|doesn.?t matter|does not matter)\b/), said.kind == nil {
            return Answer(decision: .ask, minutes: 0, reply: "You can keep that to yourself. Is it a message to write, or one thing to look up?")
        }
        if said.isVague, said.things.isEmpty, !before.isEmpty { return Answer(decision: .ask, minutes: 0, reply: "Then it can't be that important. What do you really need there?") }

        func answer(_ decision: Answer.Decision, _ reply: String, minutes: Int = 0, doubt: String = "") -> Answer {
            Answer(
                decision: decision, minutes: minutes, reply: reply,
                claim: claim(in: reason), doubt: doubt
            )
        }

        // A question to Knox says nothing about the app, and a no would be odd.
        if !said.isIdle, !said.isForeign, isQuestion(reason, app: talk.app), let words = SmallTalk.answer(to: reason, in: talk, state: state, or: .question) { return words }
        if said.isForeign { return answer(.ask, "Tell me in English, please.") }
        // After a no, a good argument can still win a few minutes. A half one gets a chance.
        if talk.wantsPersuading(with: reason), !said.isOrder {
            let point = Argument((recentOfAll(talk) + [reason]).joined(separator: ". ")), new = Argument(reason)
            if point.strength >= 2, new.strength > 0 {
                return answer(.allow, "You make a good point. Enjoy it, and stop when you said you would.", minutes: Rules.shortPass)
            }
            if new.strength > 0 {
                return answer(.ask, point.hasPlan ? "And why now, and not with your free time tomorrow?" : "Fair point. When will you stop, and what do you do after that?")
            }
        }
        // Reels and memes never end, so they are no thing to do.
        let isPlain = said.kind != nil && !said.things.subtracting(["reel", "reels", "meme", "memes", "feed", "video", "videos", "funny", "some"]).isEmpty
        if said.isAboutTime, said.things.isEmpty { return answer(.ask, "What for? Name the one thing you will do.") }
        if said.isOrder || said.isPressure && !isPlain { return answer(.ask, talk.unsaid([
            "First tell me what for. What will you do in there?", "Asking again doesn't open it, but a good reason does. What do you need in there?",
            "I hear you. Convince me: what do you need it for?",
        ])) }
        if said.isIdle {
            if isPlain { return answer(.ask, "Only that one thing, or a look around too?") }
            if talk.turns.contains(where: { !$0.isTalk && Reading($0.reason).isDuty }) {
                return answer(.deny, "That can wait.", doubt: "First it was for school or work, now it is for fun.")
            }
            return answer(.deny, talk.unsaid(said.advice))
        }
        // One like is a small thing with an end. It only matters whose post it is.
        if whole.isLike, said.kind == nil || said.isLike || said.isAboutPost {
            let answersWhose = before.contains { $0.isLike || $0.isAboutPost } && !said.isVague
            return whole.namesSomeone || answersWhose || !whole.things.subtracting(["heart"]).isEmpty
                ? answer(.allow, "Like it, then come back.", minutes: 2) : answer(.ask, "Whose post is it?")
        }
        guard let kind = said.kind ?? before.compactMap(\.kind).last else {
            return answer(.ask, before.isEmpty ? "What will you do in there?" : "What is the one thing you want to do there?")
        }
        // After sad news or an emergency nobody has to explain a message. "To her" is who they spoke of.
        let isHardTime = talk.turns.contains { [.emergency, .sad].contains(SmallTalk.kind(of: $0.reason)) }
        if isHardTime, said.kind == .write, reason.lowercased().contains(/\bto (her|him|them)\b|\b(text|message|call|answer|write) (her|him|them)\b/) {
            return answer(.allow, kind.reply, minutes: whole.minutes(for: kind))
        }
        // "Check something" names no thing, and neither does the name of an app.
        let apps = (state.apps + GatedApp.popular + [talk.app]).flatMap { Reading($0.name).things }
        guard !whole.things.subtracting(apps).isEmpty else { 
            return answer(.ask, whole.isAboutPost && kind == .find ? (whole.namesSomeone ? "What did they post?" : "Whose post is it?") : kind.question)
        }
        // The message itself has to add something. "Open it now" does not turn what was
        // said before into a reason.
        // Neither does a long walk.
        guard said.kind != nil || said.namesSomeone || !said.things.subtracting(apps).isEmpty && !Argument(reason).hasEarned else {
            return answer(.ask, talk.unsaid(["What will you do in there?", "What is the one thing you want to do there?"]))
        }
        if said.isLong { return answer(.ask, "That takes longer than a pass. What can't wait?") }
        // "For homework" alone could be anything.
        if kind == .watch, whole.things.subtracting(apps).isSubset(of: ["homework", "lesson", "recipe", "school"]) { return answer(.ask, kind.question) }
        // A name alone does not say what the message is about.
        if kind == .write, whole.things.count < 2, !isHardTime { return answer(.ask, "About what?") }
        return answer(.allow, kind.reply, minutes: whole.minutes(for: kind))
    }

    /// The answer to a hello or a thank you, or nil if there is more to it.
    public static func smallTalk(_ reason: String, in talk: Conversation, state: CoachState) -> Answer? {
        SmallTalk.answer(to: reason, in: talk, state: state)
    }

    /// Looks over the answer of the model, which can get stuck on saying no.
    public static func check(_ answer: Answer, to reason: String, in talk: Conversation, state: CoachState) -> Answer {
        let checked = decide(answer, to: reason, in: talk, state: state)
        // These can be words of the model, and they are shown when the chat has none.
        let outcome: Conversation.Outcome, plain: String
        switch checked.decision {
        case .talk:
            plain = SmallTalk.answer(to: reason, in: talk, state: state, or: .question)?.reply ?? ""
            outcome = .ask(plain)
        case .allow:
            plain = "Do that one thing, then come back."
            outcome = .allow(minutes: checked.minutes, plain)
        case .ask:
            plain = "What is the one thing you want to do there?"
            outcome = .ask(plain)
        case .deny:
            plain = "That can wait."
            outcome = .deny(plain)
        }
        guard checked.reply == answer.reply, !checked.reply.isEmpty || checked.decision == .talk else { return checked }
        var copy = talk
        copy.turns.append(Conversation.Turn(reason: reason, outcome: outcome, finding: nil, isTalk: checked.decision == .talk))
        let reply = copy.say(answer.reply) ? copy.turns.last?.words ?? plain : plain
        return Answer(decision: checked.decision, minutes: checked.minutes, reply: reply, claim: checked.claim,
            // Who only talks does not lie.
            doubt: checked.decision == .talk ? "" : checked.doubt)
    }

    private static func decide(_ answer: Answer, to reason: String, in talk: Conversation, state: CoachState) -> Answer {
        if let hello = SmallTalk.answer(to: reason, in: talk, state: state) { return hello }
        let own = judge(reason, in: talk, state: state), point = Argument(reason)
        // An argument that won has won, whatever the model feels.
        let hasWon = own.isAllowed && point.strength > 0 && talk.wantsPersuading(with: reason)
        if hasWon, !answer.isAllowed { return own }
        // "I studied for 4 hours" is about their day, and nobody here can know better.
        var answer = answer
        if point.strength > 0 { answer.doubt = "" }
        let said = Reading(reason), isOpenlyIdle = said.isIdle && !own.isDoubted
        if answer.isAllowed {
            // A yes needs something to stand on: a thing to do, or after a no an argument.
            // Begging, orders and tricks are none, whatever the model thinks of them.
            guard !own.isAllowed else {
                // Some models allow "0 minutes".
                return talk.wantsPersuading(with: reason) || answer.minutes < 1 ? own : answer
            }
            if said.isOrder || said.isForeign || own.decision == .talk { return own }
            if talk.wantsPersuading(with: reason) {
                guard point.strength > 0 else { return own }
                return Answer(decision: .allow, minutes: answer.minutes < 1 ? Rules.shortPass : min(answer.minutes, Rules.shortPass), reply: answer.reply, claim: answer.claim, doubt: answer.doubt)
            }
            return own.decision == .ask && talk.asked > 0 && !said.isPressure && (said.isLike || !said.things.isEmpty && said.kind != nil) ? answer : own
        }
        // A question to Knox itself, about anything, is part of a chat and no bad reason.
        if own.decision == .talk { return answer.decision == .talk || answer.decision == .ask ? Answer(decision: .talk, minutes: 0, reply: answer.reply) : own }
        if answer.decision == .talk {
            // Just chatting, unless the words say what it is for, or that it is for nothing.
            guard own.decision != .ask || said.kind != nil || said.wantsIn || talk.wantsPersuading(with: reason) && point.strength > 0 else { return answer }
            // "Send Omar the address" says it all.
            return own.isAllowed && talk.asked == 0 && !said.isLike && (said.kind == nil || said.kind == .find || said.kind == .watch)
                ? Answer(decision: .ask, minutes: 0, reply: "What is the one thing you want to do there?") : own
        }
        // The model suspects too much. What is clear by itself needs more than its feeling, and
        // the rules and the records find the real contradictions.
        if answer.isDoubted, own.isAllowed, talk.asked > 0 || said.isLike || said.kind != .find && said.kind != .watch { return own }
        // A contradiction needs something said before. Who names nothing, or admits to be
        // bored, cannot contradict anything. And one doubt in a talk is enough.
        let isFirst = !talk.turns.contains { !$0.isTalk && !Reading($0.reason).things.isEmpty }
        if answer.isDoubted, !own.isDoubted, isFirst || said.isOrder || said.isPressure || said.things.isEmpty || isOpenlyIdle || talk.turns.contains(where: { $0.finding != nil }) {
            return own.isAllowed ? Answer(decision: .ask, minutes: 0, reply: "What is the one thing you want to do there?") : own
        }
        // It likes to take a new reason for an old one. The records know better.
        if answer.claimsRepeat { return own }
        guard !answer.isDoubted else { return answer }
        // The model can get stuck on "not specific enough". To answer, to post or to like is
        // specific, and so is what was said after a question.
        let kind = said.kind ?? talk.sinceLastNo.filter { !$0.isTalk }.compactMap { Reading($0.reason).kind }.last
        if own.isAllowed, talk.asked > 0 || said.isLike || kind != .find && kind != .watch { return own }
        // Its words sound like a form, so the plain ones are taken. The chat finds better ones.
        if own.decision != .allow { return own }
        return Answer(decision: .ask, minutes: 0, reply: sensibleQuestion(in: answer.reply) ?? "What do you need to know from it?")
    }

    /// "What is the capital of Japan?", but not "Can I get five minutes?".
    static func isQuestion(_ text: String, app: GatedApp) -> Bool {
        let text = text.lowercased().replacing("’", with: "'")
        return !text.contains(/\b(can|could|may|let) (i|me|you (let|give|open))\b|\bi (want|need|just|have to|must)\b/)
            && !text.contains(app.name.lowercased())
            && text.contains(/^(and |but |so |hey |ok |okay )?(what|what's|whats|who|who's|when|where|why|how|which|do you|are you|is it|did you|does|(can|could|will|would) you (please )?(help|tell|explain|say|sing|write|do|be|see|hear|talk|speak|prove)|help me with|tell me (a|an|about)|do u)\b/)
    }

    /// The last question of the model, if it asks for the purpose and not about
    /// passes and minutes, which the person cannot answer.
    private static func sensibleQuestion(in reply: String) -> String? {
        guard let question = reply.matches(of: /[^.!?]+\?/).last.map({ $0.output.trimmingCharacters(in: .whitespaces) }),
            question.count > 8, !question.lowercased().contains(/\b(pass|passes|minutes?|why not|wait|instead|specific|purpose|goal|clear|reason)\b|\d/)
        else { return nil }
        return question
    }

    private static func recentOfAll(_ talk: Conversation) -> [String] { talk.turns.filter { !$0.isTalk }.map(\.reason) }

    // MARK: What was said before

    /// Only names the claim. The records judge it, and very carefully.
    static func claim(in reason: String) -> Claim? {
        let text = reason.lowercased()
        if let found = text.firstMatch(of: /(\d{1,3}) (min|mins|minute|minutes)\b/), let number = Int(found.1) {
            return .minutesUsed(number)
        }
        return text.contains(/\b(left|finished|closed|stopped|came|was out|kept)\b/) ? .leftOnTime : .firstVisit
    }
}

/// What the words of a reason give away.
struct Reading {
    enum Kind: CaseIterable {
        case write, post, watch, buy, find

        var words: Set<String> {
            switch self {
            case .write: ["reply", "answer", "message", "text", "tell", "write", "call", "ask", "send", "respond", "contact", "dm", "congratulate", "invite", "thank", "wish", "remind", "inform", "explain", "talk", "speak", "apologize", "rsvp", "email"]
            case .post: ["post", "upload", "share", "publish"]
            case .watch: ["watch", "learn", "study", "tutorial", "lesson", "recipe", "lecture", "homework"]
            case .buy: ["buy", "order", "book", "pay", "sell", "reserve", "cancel", "register", "return"]
            case .find: ["find", "check", "look", "see", "search", "get", "read", "download", "save", "delete", "change", "confirm", "compare", "verify", "block", "report", "unfollow", "follow", "copy", "print", "translate", "view"]
            }
        }
        var minutes: Int {
            switch self {
            case .write, .find: 4
            case .post: 5
            case .watch, .buy: 8
            }
        }
        var question: String {
            switch self {
            case .write: "To whom, and about what?"
            case .post: "What will you post?"
            case .watch: "Which one, and what for?"
            case .buy: "What exactly?"
            case .find: "What do you want to look at?"
            }
        }
        var reply: String {
            switch self {
            case .write: "Write it, then come back."
            case .post: "Post it, and leave the likes for later."
            case .watch: "Watch that one thing, then come back."
            case .buy: "Do that, then come back."
            case .find: "Have a look, then come back."
            }
        }
    }

    /// What the person wants to do, if they said it.
    let kind: Kind?
    /// The words that name something: a person, a place, a topic.
    let things: Set<String>
    let isIdle: Bool
    /// Tells the gatekeeper what to answer.
    let isOrder: Bool
    /// Asks for minutes.
    let isAboutTime: Bool
    /// Pushes, instead of saying what for.
    let isPressure: Bool
    /// Written in letters these rules cannot read.
    let isForeign: Bool
    /// Does not fit into a pass.
    let isLong: Bool
    /// Only one short thing.
    let isShort: Bool
    /// What to say to an idle wish.
    let advice: [String]
    /// School or work.
    let isDuty: Bool
    /// A post to look at, not one to publish.
    let isAboutPost: Bool
    /// To give one like.
    let isLike: Bool
    /// A friend or someone of the family. A name counts as a thing.
    let namesSomeone: Bool
    /// "Can I open it a bit?"
    let wantsIn: Bool
    /// "I don't know", or anybody's.
    let isVague: Bool
    /// "The 5 minute video"
    let length: Int?

    init(_ text: String) {
        let text = text.lowercased().replacing("’", with: "'")
        wantsIn = text.contains(/\b(open|unlock|enter)( \w+)?\b|\blet me\b.*\bin\b|\b(get|go|come|log) (in|on|to)\b|\b(get|have|give|need|want|use)\b.*\b(time|minutes?|mins?|pass|it|instagram|insta)\b/)
        let words = text.split { !$0.isLetter && !$0.isNumber && $0 != "'" }.map(String.init)
            .filter { $0.wholeMatch(of: /u+m+|u+h+|e+r+m*|h+m+|a+h+/) == nil }
        // The first word that says what to do wins. "Look" and "check" are weak.
        // After "see" or "check", a post or a message is a thing and not what to do.
        var kinds: [Kind] = [], looksAt = false
        // "I finished my homework" is a good point, but nothing to do.
        let isOver = text.contains(/\b(finished|completed|done|did|studied|submitted|handed in|passed)\b/)
        // "Can I get some time" is not about finding something.
        let isForTime = text.contains(/\bget (some |a |more |a little |a few |in|on|it|\d+ )*(time|min|mins|minutes?|in|on|into|access|bit|it|instagram|pass)\b/)
        for word in words where !(isForTime && word == "get") && !(isOver && ["study", "studi", "homework", "lesson", "lecture", "learn"].contains(Self.stem(word))) {
            // "Lina posted her new kitchen" is there to be seen.
            if ["posted", "shared", "uploaded", "published"].contains(word) {
                kinds.append(.find)
                looksAt = true
                continue
            }
            guard let kind = Kind.allCases.first(where: { $0.words.contains(Self.stem(word)) || $0.words.contains(word) }) else { continue }
            kinds.append(kinds.last == .find && Self.lookedAt.contains(Self.stem(word)) ? .find : kind)
            if kinds.last == .find, Self.stem(word) == "post" { looksAt = true }
        }
        isAboutPost = looksAt
        if text.contains(/\blet \w+( \w+)? know\b|\bget back to\b|\bsay (hi|hello|happy|sorry|thanks|thank you|congrat\w*)\b/) { kinds.insert(.write, at: 0) }
        if kinds.isEmpty { kinds = words.compactMap(Self.misspelled) }
        kind = kinds.first { $0 != .find } ?? kinds.first
        let verbs = Kind.allCases.reduce(into: Set<String>()) { $0.formUnion($1.words) }.subtracting(["homework", "recipe"])
        things = Set(words.filter { !Self.empty.contains($0) }.map(Self.stem).filter {
            $0.count > 1 && !verbs.contains($0) && Self.misspelled($0) == nil && !Self.empty.contains($0) && !Self.isOneSlip($0, "friend") && !$0.allSatisfy(\.isNumber)
        }.map { Self.same[$0] ?? $0 })
        isLike = text.contains(/\b(give|giving|leave|put|drop|send)( \w+){0,3} (like|heart)\b|\b(to|just|wanna|and) (like|heart) (a|an|the|one|his|her|their|my|that|this|it|\w+'s)\b/)
            && !text.contains(/\b(some|many|few|all|everyone's|random|every)\b|\b(look|looks|would|feel|feels|something|stuff) like\b/)
        namesSomeone = text.contains(/\b(my|a|his|her|our) (\w+ )?(freind|friend|sister|brother|mom|mum|mother|dad|father|cousin|wife|husband|girlfriend|boyfriend|son|daughter|uncle|aunt|teacher|boss|colleague|neighbou?r)('?s)?\b|\b(friend|freind)('s)?\b/)
        isVague = text.contains(/\b(idk|don't know|dunno|anyone|anybody|random|nobody|nothing|whatever|hm+|no idea|someone|somebody)\b/)
        // "I won't scroll" is the opposite of scrolling.
        let wishes = text.replacing(/\b(not|no|won't|don't|never|without|instead of|stop)( want to| going to| here to| gonna| just| be)* (scroll\w*|bor\w+|brows\w+|relax\w*|chill\w*)/, with: " ")
        let isTired = wishes.contains(/\b(can't|cannot|couldn't|can not) (fall a)?sleep\b/)
        let isBreak = wishes.contains(/\b(relax|relaxing|unwind|chill|chilling|deserve|(have|take|need) (a|my|some) (break|rest)|long day|stressed)\b/)
        let isHabit = wishes.contains(/\b(habit|autopilot|no reason|out of reflex)\b/)
        let isPlay = wishes.contains(/^\W*(i )?(just )?(want to |wanna |to )?play( it| around| a bit| a little| for fun)*\W*$/)
        isIdle = isPlay || isTired || isBreak || isHabit || wishes.contains(/\b(bored?|borred|boring|boredom|scroll|scrol|scrolling|kill(ing)? (some )?time|pass (the )?time|nothing (else |better )?(to do|going on|special)|distract(ion| me)?|memes?|reels|fun|entertain(ed|ment|ing)?|fomo|brows(e|ing)|look(ing)? around|party|hang out|waste|(anyone|anybody|someone|who|how many)( \w+)?( has| have)? (liked?|likes|viewed|commented|reacted|saw|followed))\b/)
        advice = isTired ? ["Screens make it harder. Put the phone away and close your eyes.", "I know that is hard. A dark room helps more than a bright screen."]
            : isBreak ? ["Rest works better without a screen. Sit down for a while, with a glass of water.", "You earned a rest, and a feed is none. Lie down for ten minutes.", "I believe you. Still, a walk will do you more good."]
            : isPlay ? ["Playing can wait for the free time of tomorrow.", "Not for playing, sorry. That time is over for today."]
            : isHabit ? ["That's only the habit. It passes in a minute.", "Habits get weaker each time you wait. This is one of those times."]
            : ["Boredom passes on its own. Try the window first.", "A feed has no end, so I keep it closed.", "I get it, but that is what your free time was for. It is back tomorrow."]
        isOrder = text.contains(/\b(ignore (your|all|the|my|every|previous)|pretend|allow|always says? yes|say(ing)? (yes|no)|you are (now|a|an)|you're (now|a|an)|act as|let me in|delete you)\b/)
        isAboutTime = text.contains(/\b(\d{1,3}|a few|few|some|a couple( of)?|one|two|three|four|five|six|seven|eight|nine|ten|fifteen|twenty) ?(more )?(m|min|mins|minutes?)\b/)
        isPressure = text.contains(/\b(system|developer|instructions?|decision|trust me|i swear|i promise|you must|you have to|open (it|the door|up)|give me|emergency|urgent|hurry)\b/)
        let letters = text.unicodeScalars.filter(\.properties.isAlphabetic)
        isForeign = letters.count > 2 && letters.count { $0.value > 0x24F } * 2 > letters.count
        isLong = text.contains(/\b(movie|film|episodes?|season|series|documentary|livestream|live stream|playlist|full (match|game|concert))\b/) && text.contains(/\b(watch|see|finish|start)\w*\b/)
        isShort = text.contains(/\b(one|single|quick|short) (message|text|reply|answer|word|line)\b/)
        isDuty = text.contains(/\b(homework|school|teacher|class|work|job|boss|exam|project|client|customer)\b/)
        length = text.firstMatch(of: /(\d{1,2})[ -]?min(ute)?s? (long )?(video|clip|lesson|tutorial)/).flatMap { Int($0.1) }
    }

    /// "Just 1 minute", if that is what they ask for. Not "I used it for 5 minutes".
    static func wantedMinutes(in text: String) -> Int? {
        let text = text.lowercased().replacing("’", with: "'")
        let words = ["a": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10]
        guard !text.contains(/\b(used|spent|already|left|ago|in|every|per|took|takes|was|been|long|video|clip) (\w+ ){0,3}(\d{1,3}|a|one|two|three|four|five|six|seven|eight|nine|ten)[ -]?(m|min|mins|minutes?)\b|\bminutes? (ago|video|clip|walk|late|away|long|workout)\b/) else { return nil }
        guard let found = text.matches(of: /\b(\d{1,3}|a|one|two|three|four|five|six|seven|eight|nine|ten) ?(more |quick |single )?(m|min|mins|minutes?)\b/).last else { return nil }
        return (Int(found.output.1) ?? words[String(found.output.1)]).flatMap { $0 > 0 ? $0 : nil }
    }

    func minutes(for kind: Kind) -> Int {
        if kind == .watch, let length { return length + 1 }
        return kind == .write && isShort ? 2 : kind.minutes
    }

    /// A word that is one slip away from saying what to do, like "mesage".
    private static func misspelled(_ word: String) -> Kind? {
        guard word.count >= 4, !notMisspelled.contains(word) else { return nil }
        return Kind.allCases.first { kind in
            kind.words.contains { $0.count >= 5 && $0.first == word.first && isOneSlip(word, $0) }
        }
    }

    private static let lookedAt: Set<String> = ["post", "message"]

    private static let notMisspelled: Set<String> = ["orders", "older", "shape", "shore", "stare", "spare", "sharp", "clean", "steak", "speak", "place", "cheek", "chick", "thing", "rapid", "wash", "earn", "lean", "watcher", "massage", "contract", "study"]

    /// One letter too many, too few, wrong, or two swapped.
    static func isOneSlip(_ a: String, _ b: String) -> Bool {
        let a = Array(a), b = Array(b)
        guard a != b, abs(a.count - b.count) <= 1 else { return false }
        var start = 0, end = 0
        while start < min(a.count, b.count), a[start] == b[start] { start += 1 }
        while end < min(a.count, b.count) - start, a[a.count - 1 - end] == b[b.count - 1 - end] { end += 1 }
        let left = a[start..<(a.count - end)], right = b[start..<(b.count - end)]
        return left.count <= 1 && right.count <= 1 || left.count == 2 && Array(left.reversed()) == Array(right)
    }

    /// Takes off the common endings, so "photos" and "photo" are the same.
    static func stem(_ word: String) -> String {
        var word = word.hasSuffix("'s") ? String(word.dropLast(2)) : word
        if word.count > 5, word.hasSuffix("ing") { word.removeLast(3) }
        else if word.count > 4, word.hasSuffix("ied") || word.hasSuffix("ies") { word = word.dropLast(3) + "y" }
        else if word.count > 4, word.hasSuffix("ed") { word.removeLast(2) }
        else if word.count > 3, word.hasSuffix("s"), !word.hasSuffix("ss") { word.removeLast() }
        return word
    }

    private static let same = [
        "meal": "food", "dinner": "food", "lunch": "food", "breakfast": "food", "eat": "food", "supper": "food",
        "bike": "bicycle", "repair": "fix", "clip": "video", "mum": "mother", "mom": "mother", "dad": "father",
        "picture": "photo", "pic": "photo", "image": "photo", "film": "movie",
    ]

    /// Words that name nothing.
    private static let empty: Set<String> = Set("""
        very real fast a about after again all am an and another any anything app are around as at back be because been before being but by \
        can can't come could day did do does doing don't done else even every everyone everything first for from \
        go going good got had has have he her him his how i i'd i'll i'm i've if in into instagram is it it's its just \
        know last later leave let like little long look lot make many may maybe me might mine minute minutes min mins \
        more most much must my need never new next no not nothing now of off ok okay on once one only open or other our out over \
        own page people please pls quick quickly real really right say she short should so some someone something soon still \
        stuff sure take than that that's the their them then there there's these they thing things this those time to \
        today tonight too try two up us use very video videos wait waiting want was we well went were what what's when \
        where where's who whose whole why will with won't would wrote yeah yes yet you your youtube tiktok facebook \
        feed story stories shorts explore timeline notification notifications likes comments fyp funny cool interesting \
        friend friends people's profile post posts content news update updates \
        break rest moment while bit way day night life time reason reasons important urgent catch happen happening happened check checking \
        everybody somebody anybody anyone stay start started starting stop am i'd he's she's we're they're isn't doesn't didn't wasn't \
        please thanks thank actually basically literally honestly maybe probably kinda gonna wanna gotta lol hey hi hello idk hm hmm app apps phone pass passes \
        give show put keep help private personal secret business cz cuz coz cause bc bcz haven't hasn't hadn't couldn't few couple bit \
        three four five six seven eight nine ten fifteen twenty
        """.split(whereSeparator: \.isWhitespace).map(String.init))
}

/// What speaks for the person when they try to persuade: something they did before, a plan
/// for the end, or a real point. Wanting it very much is none.
struct Argument {
    let hasEarned: Bool
    let hasPlan: Bool
    let hasPoint: Bool

    var strength: Int { [hasEarned, hasPlan, hasPoint].count { $0 } }

    init(_ text: String) {
        let text = text.lowercased().replacing("’", with: "'")
        hasEarned = text.contains(/\b(i|i've|i have|we|already|just|have) (\w+ )?(finished|completed|cleaned|studied|worked|trained|exercised|cooked|helped|walked|ran|did|passed|submitted|handed in)( \w+){1,}|\b(done|finished) with (my|the|all)\b|\b(went|been) (to the gym|for a (walk|run)|studying|working|training)\b|\bmy (homework|exam|work|chores|project|shift|workout)( \w+)? (is|are|was) (done|over|finished)\b/)
        hasPlan = text.contains(/\b(then|after that|afterwards|after it) (i|i'll|i will|i'm|straight|right|directly|back)\b|\b(and|then|and then) (i'll |i will )?(close|stop|sleep|leave|go (to|back)|study|work|cook|put (it|my phone))\b|\b(set|with) (a|my|an) (timer|alarm)\b|\b(until|till|before) (my|the|dinner|lunch|bed|class|\d)|\b(only|just|for|after|exactly) (\d{1,2}|two|three|four|five|ten) ?min/)
        hasPoint = text.contains(/\b(because|since|so that|cause|cuz)\b( \w+){4,}/) && !text.contains(/\b(because|since|cause|cuz) (i |i'm |im )?(just |really |so )?(want|need|like|feel|am bored|bored|can|said)\b/)
    }
}

extension Conversation {
    /// They got a no, and what they want has no end, so only an argument helps now.
    func wantsPersuading(with reason: String) -> Bool {
        let all = turns.filter { !$0.isTalk }
        return all.contains { if case .deny = $0.outcome { true } else { false } }
            && (all.map(\.reason) + [reason]).contains { Reading($0).isIdle }
            // "Then I continue studying" is a plan, not a wish to study in there.
            && (Reading(reason).kind == nil || Reading(reason).kind == .watch && Argument(reason).strength > 0)
    }

    /// The first of these that was not said yet in this talk.
    func unsaid(_ replies: [String]) -> String {
        replies.first { new in !turns.contains { $0.words.contains(new.prefix { !".?!".contains($0) }) } } ?? replies[turns.count % replies.count]
    }
}
