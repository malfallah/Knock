import Foundation

/// A real chat with the model: what it knows, what was said on both sides, and the new message.
public struct ChatPrompt: Sendable {
    public let instructions: String
    public let history: [(them: String, you: String)]
    public let message: String
}

/// What was decided is one thing, how it is said another. The rules decide, and the
/// model leads the talk. The text of the rules is only what is said when there is no
/// model, or when its words would not fit the decision.
extension Briefing {
    /// What Knox says before anybody wrote.
    public static func opening(app: GatedApp, state: CoachState) -> String {
        let user = state.settings.userName
        return "Hi\(user.isEmpty ? "" : " \(user)"). What do you need from \(app.name)?"
    }

    /// The chat with what the model has to answer now. Nil before the first message, and
    /// when the plain words are best.
    public static func chat(for talk: Conversation, state: CoachState, now: Date) -> ChatPrompt? {
        // In an emergency nobody waits for nice words. A name is no guess, and how it
        // works is told as it is.
        guard let turn = talk.turns.last, ![.emergency, .myName, .help].contains(SmallTalk.kind(of: turn.reason)) else { return nil }
        let user = state.settings.userName, app = talk.app.name, them = user.isEmpty ? "the owner of this iPhone" : user
        // A small model tells everything it is told, so it only hears what matters now.
        var facts = "It is \(clock(now)) on \(now.formatted(.dateTime.weekday(.wide).month(.wide).day().year()))."
        if turn.isTalk, SmallTalk.kind(of: turn.reason) != .sad, turn.reason.lowercased().contains(/\b(pass|passes|left|time|much|many|often|usage|used|use|long|minutes|today|limit)\b/) {
            facts += " Passes left today: \(state.passesLeft), each for \(Rules.longestPass) minutes at most."
            let use = state.use(of: talk.app, now: now)
            if use.visits > 0, !state.hasGaps {
                facts += " Today \(app) was opened \(use.visits) times, together \(FactCheck.minutes(use.seconds))."
            }
        }
        let instructions = """
            You are \(state.settings.keeperName), a friendly doorkeeper, and you chat with \(them). The free time \
            of today is over, so you keep \(app) closed. You only open it for one small thing they tell you, \
            like answering a friend.

            Write like a friend in a text message: one or two short sentences, plain words, no emoji. \
            Always react to their last message. Do not repeat what was said before. You only \
            guard the door: you see nothing in \(app), and you do nothing there for them. \
            Say "you" to them, and never talk as if you were them.

            This is how you sound:
            \(examples.map { "Them: \($0)\nYou: \($1)" }.joined(separator: "\n"))

            \(facts)

            \(task(for: turn, in: talk, app: app))
            """
        return ChatPrompt(
            instructions: instructions,
            history: talk.turns.dropLast().suffix(fullTurns).map { ($0.reason, $0.words) },
            message: turn.reason
        )
    }

    /// A small model learns more from these than from any rule. They are about other things,
    /// because it likes to copy them.
    static let examples = [
        ("My cat is sick", "Oh no, I hope they feel better soon."),
        ("What's 3 times 17?", "That's 51."),
        ("I got the job", "Congratulations! You worked hard for that."),
    ]

    /// One thing to do for the next message, and nothing else.
    private static func task(for turn: Conversation.Turn, in talk: Conversation, app: String) -> String {
        if let finding = turn.finding {
            let wrong = finding.kind == .untrue ? "That is not true, because you saw: \(finding.because)." : "You find that hard to believe: \(finding.because)"
            return "Now: \(wrong) Tell them so kindly, and ask what it is really for."
        }
        switch turn.outcome {
        case .ask where turn.isTalk:
            // Not after every sentence. Nobody likes that either.
            let hasAsked = talk.turns.dropLast().last?.words.contains("?") ?? false
            let lead = hasAsked ? " Do not ask what they need, you did that already." : " Then ask what they need from \(app)."
            return switch SmallTalk.kind(of: turn.reason) {
            case .hello: "Now: greet them back in a few words, and ask what they need from \(app)."
            case .time, .passes, .whoAreYou, .joke, .howLong, .help: "Now: tell them this in your own words, and keep every number: \(turn.words)"
            case .emergency: "Now: be short and serious, and tell them exactly this: \(turn.words)"
            case .sad: "Now: something sad happened to them. Be warm, in one or two short sentences. Do not ask what they need from \(app)."
            case .what: "Now: they did not understand you. Tell them this in simple words: \(turn.words)"
            case .why: "Now: tell them why, in your own words: \(turn.words)"
            case .thanks, .bye: "Now: answer that kindly in a few words. Ask nothing."
            default: "Now: they are only chatting. Answer their message directly. If you do not know it, say so." + lead
            }
        case .ask(let question):
            return "Now: do not open yet. Ask them this in your own words: \(question)"
        case .deny(let reason):
            return "Now: say no, in a kind way, and react to what they said. Tell them: \(reason)"
        case .allow(let minutes, let reply):
            return "Now: say yes, you open \(app) for \(minutes) minutes, for just that. Tell them: \(reply) Ask nothing."
        }
    }
}

extension Conversation {
    /// Takes over the words of the model for the last answer, if they fit what was decided.
    /// Returns whether they did.
    @discardableResult
    public mutating func say(_ text: String, facts: String = "") -> Bool {
        guard let turn = turns.last else { return false }
        var words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        words = words.replacing(/^(You|Them|[A-Z]\w+( \w+)?):\s+/, with: "").trimmingCharacters(in: CharacterSet(charactersIn: "\"“” "))
        // Nobody says good morning with every sentence.
        if SmallTalk.kind(of: turn.reason) != .hello {
            words = words.replacing(/^([Gg]ood )?([Mm]orning|[Aa]fternoon|[Ee]vening|Hi|Hey|Hello)( there)?(,? [A-Z]\w+)?[,.!]\s+/, with: "")
        }
        // "*opens the door*" is theatre.
        guard !words.contains("*") else { return false }
        words = Self.short(words, sentences: turn.isTalk ? 3 : 2, letters: 280)
        words = words.prefix(1).uppercased() + words.dropFirst()
        guard words.count > 1, words.contains(where: \.isLetter), !words.contains("Them:"), Self.isPlain(words) else { return false }

        let old = turn.words, outcome: Outcome
        guard !Self.actsForThem(words), !words.lowercased().contains("my \(app.name.lowercased())") else { return false }
        let lower = words.lowercased().replacing("’", with: "'")
        // No sentence comes twice, but the time does when they ask twice.
        let isFact = [.time, .passes].contains(SmallTalk.kind(of: turn.reason))
        let before = Set(turns.dropLast().flatMap { Self.sentences($0.words) } + Briefing.examples.flatMap { Self.sentences($0.1) })
        words = words.matches(of: /[^.!?]+[.!?]*/).map { String($0.output) }
            .filter { isFact || Set(Self.sentences($0)).isDisjoint(with: before) }.joined().trimmingCharacters(in: .whitespaces)
        guard !words.isEmpty else { return false }
        if case .ask = turn.outcome, !turn.isTalk { words = Self.asking(turn.words, in: words) }
        // Nobody is called a liar without a finding.
        guard turn.finding != nil || !lower.contains(/\b(lying|lies?|liar|truth|pretending|excuses?|nonsense|made up)\b/) else { return false }
        // Nor can it see what waits in there.
        guard !lower.contains(/\byou('ve| have)( got)? (a lot of|many|new|some|lots of|no( new)?|\d+( new)?) (messages?|posts?|likes?|comments?|notifications?|followers?|requests?|dms?)\b/) else { return false }
        // Something untrue is named, not hidden.
        if turn.finding?.kind == .untrue, !lower.contains(/\b(saw|seen|match|know (you|that)|already|before|visits?|times|minutes?|not true|true)\b/) { return false }
        let opens = lower.contains(/\b(go ahead|come (on |right )?in|go (on )?in|the door is open|i'll (open|let you)|i will (open|let you)|i'm opening|you may enter|you can (open|go in|have)|(i'll|i will|i can) give you|you've got \d+|here are \d+|good reason|while you're in there|you're in(side)?(?=[.,!])|come (on )?in|enjoy (your|the) (\d+|time|minutes?|pass|visit|scroll\w*))\b|\b(i'll|i will|i'm going to|let me|i can|i'm|i am) (just |gladly |now |happily )?(open|opening|unlock|unlocking|let you|letting you|keep the door open)\b|\bdoor('s| is)? (now )?open(ed)?\b(?! for one)/) || Self.soundsLikeYes(lower)
        switch turn.outcome {
        case .ask:
            let isTalk = turn.isTalk
            let asked = turns.dropLast().compactMap { if case .ask(let old) = $0.outcome { old } else { nil } }
            // A hello is short, and a fact is told as it is.
            if isTalk, let kind = SmallTalk.kind(of: turn.reason) {
                // It is an AI, and says so when it is asked.
                if kind == .whoAreYou, turn.reason.lowercased().contains(/\b(robot|ai|bot|human|real)\b/), !lower.contains(/\b(ai|robot|bot)\b/) || lower.contains(/\b(no|not|human|person)\b/) { return false }
                // How it works inside is nothing to tell.
                if Self.plain(words).count > 45 || lower.contains(/\b(your|next|each) messages?\b/) { return false }
                if kind == .emergency, !lower.contains(old.contains("below") ? "emergency pass" : "call") || !lower.contains("write") { return false }
                if kind == .whoAreYou, words.contains(where: \.isNumber) || lower.contains(/\b(chat ?gpt|gpt|openai|google|gemini|siri|alexa|meta|technology)\b/) { return false }
                if kind == .hello, Self.plain(words).count > 16 { return false }
                if kind == .what || kind == .why, !lower.contains(/\b(time|reason|free|closed|tomorrow|want|need|do|open|minutes)\b/) { return false }
                if kind == .time || kind == .passes, !Self.numbers(in: old).isSubset(of: Self.numbers(in: words)) { return false }
            }
            // A bare "Yes" is one, and an earlier pass is worth a word.
            guard !lower.contains(isTalk ? /^(yes|yeah|yep|sure|ok|okay)[.! ]*$/ : /^(yes|yeah|yep)\b.*/) else { return false }
            guard !old.hasPrefix("You had a pass") || lower.contains(/\b(pass|already|earlier|before|again|\d+:\d+)\b/) else { return false }
            guard !opens, isTalk || words.contains("?") || lower.contains("tell me"), isTalk || !asked.contains(where: { Self.isSameQuestion($0, words) }) else { return false }
            outcome = .ask(words)
        case .deny(let plain):
            guard !opens, !lower.contains(/^(yes|yeah|yep|sure|of course|absolutely|certainly|fine|alright|all right|deal)\b/) else { return false }
            // What they did is not doubted without a finding, and long tales are made up.
            guard !lower.contains(/\b(impossible|not possible)\b/), Self.sentences(words).allSatisfy({ Self.plain($0).count <= 14 }) else { return false }
            // Kind words alone sound like a yes.
            if !lower.contains(/\b(no|not|n't|can't|won't|don't|isn't|closed|shut|tomorrow|without|instead|wait|passes|rest|walk|sleep|water|window|later)\b/) {
                words = "\(Self.short(words, sentences: 1)) \(Self.short(plain, sentences: 1))"
            }
            outcome = .deny(words)
        case .allow(let minutes, _):
            guard !words.contains("?"), !lower.contains(/\b(is|are|time's) (up|over)\b/), !lower.contains(/^(no|nope|not)\b|\b(not|never|n't) (\w+ )?(open|opening|let|letting|allow|allowed|unlock)\b|n't (open|let|allow|unlock)/), lower.contains(/\b(yes|yeah|sure|okay|ok|all right|alright|of course|fine|go|open|opening|minutes?|good point|have fun|enjoy|deal|come back|see you|tell|say)\b/), !lower.contains(/\b(can't|cannot|can not|won't open|stays (closed|shut)|not now|denied|sorry)\b/) else { return false }
            // "10 minutes" for a pass of 8 would be a lie.
            let counts = ["a": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "fifteen": 15, "twenty": 20, "thirty": 30]
            for match in lower.matches(of: /(\w+)[ -](more |quick |whole )?min(ute)?s?\b/) {
                guard let said = Int(match.output.1) ?? counts[String(match.output.1)] else { continue }
                guard said == minutes else { return false }
            }
            outcome = .allow(minutes: minutes, words)
        }
        // It may only name numbers that are known. In a free talk that goes for the time
        // and the minutes, but not for the year of a film.
        var known = Self.numbers(in: ([old, turn.finding?.because ?? "", turn.finding?.said ?? ""] + turns.map(\.reason)).joined(separator: " "))
        if case .allow(let minutes, _) = outcome { known.insert("\(minutes)") } else { known.formUnion(Self.numbers(in: facts)) }
        let named = turn.isTalk
            ? Self.numbers(in: lower.matches(of: /\d+:\d+|\d+\s*(min|minutes?|hours?|passes|pass|times|am|pm|a\.m|p\.m)\b/).map { String($0.output.0) }.joined(separator: " "))
            : Self.numbers(in: words)
        guard named.isSubset(of: known) else { return false }
        // The "30" of the date makes 2:30 no right time.
        guard words.matches(of: /\d+:\d+/).allSatisfy({ (facts + " " + old).contains($0.output) }) else { return false }
        if !turn.isTalk, case .ask = outcome {} else if !turn.isTalk, Self.plain(words).count < 3 { return false }
        let isRepeat = old.hasPrefix("You had a pass"), remembers = Answer(decision: .ask, minutes: 0, reply: words).claimsRepeat
        guard isRepeat || !remembers || turn.isTalk && turns.count > 1 else { return false }
        // Never claim to remember what it cannot know.
        turns[turns.count - 1] = Turn(reason: turn.reason, outcome: outcome, finding: turn.finding, isTalk: turn.isTalk)
        return true
    }

    /// Small models like to sound clever. Knox talks plainly.
    private static func isPlain(_ words: String) -> Bool {
        !words.lowercased().contains(/\b(huh|buddy|pal|champ|sport|chasing|weaving|lining up|the angle|what's the story|spill|scoop|quest|vibes?|specific|purpose|goals?|calendar|plan(ning)? your day|as an ai|language model)\b/)
    }

    /// The many ways to say yes, for when the door stays closed.
    private static func soundsLikeYes(_ lower: String) -> Bool {
        lower.contains(/\b(just |now |happily )?opening (it|up|the|this)\b|\b(open|unlock) (it |the door |this )?(up )?for you\b/)
            || lower.contains(/\byou('re| are| have|'ve)? (now |got |all )?(allowed|permission|cleared|approved|welcome to|free to|good to go|set|earned (it|this|that|a|some|your))\b/)
            || lower.contains(/\byou('re| are) (now )?(going|getting|coming|heading) in\b|\byou('ll| will) be (in|open|inside)\b|\b(can|may|will) be let in\b/)
            || lower.contains(/\byou (may|can|could) (now |just )?(go|use|scroll|browse|enter|proceed|take (a|\d|some)|get (a|\d|some)|have (a|\d|some|it))\b/)
            || lower.contains(/\b(just|only|for|take|have|got|get|here's|here are) (a few|a couple of|a|one|two|three|five|ten|\d+) (more |quick )?minutes?\b/)
            || lower.contains(/\b(permission|pass|access|request|wish|time) (is )?(granted|approved|accepted)\b|\b(be my guest|knock yourself out|have fun|have at it|help yourself|off you go|in you go|right this way|step (in|inside|through)|you win|you got it|as you wish|it's yours|it's open|it's unlocked)\b/)
    }

    /// Knox opens a door. It likes, sends and looks at nothing.
    private static func actsForThem(_ words: String) -> Bool {
        words.lowercased().replacing("’", with: "'").contains(/\b(i'll|i will|i can|let me|i'm going to|(you )?(want|wanted|need|needed|like|asked|asking) me to|should i) (\w+ )?(look|like|give|send|check|look|reply|post|write|message|show|find|see|see if|text|answer|do that|scroll|browse)\b/)
            // Nor does it want to go in itself.
            || words.lowercased().replacing("’", with: "'").contains(/\bi('m| am)? (not |just |really )*(allowed to|supposed to|trying to|can't|cannot|need to|have to|want to|got to) (just |mindlessly |only )*(scroll|browse|relax|play|watch (a|some|reels|videos)|stay focused|focus|work|post|do that)\b/)
    }

    /// The model may react as it likes, but it has to ask the right thing. A question about
    /// something else makes way for ours.
    private static func asking(_ question: String, in words: String) -> String {
        func last(_ text: String) -> String? { text.matches(of: /[^.!?]+\?/).last.map { $0.output.trimmingCharacters(in: .whitespaces) } }
        guard let ours = last(question) else { return words }
        let asks: Set = ["what", "who", "whose", "which", "why", "how", "when", "whom", "for", "do", "it", "that", "they", "did", "need", "know", "your", "s", "is", "one", "thing", "from", "about", "exactly", "will", "in", "there", "want", "look", "at", "really", "you", "to", "the", "and"]
        let topic = Set(plain(ours)).subtracting(asks)
        if let theirs = last(words) {
            let said = plain(theirs)
            if topic.isEmpty ? Set(said).isDisjoint(with: ["time", "long", "minutes", "minute"]) && said.contains(where: { ["what", "which", "why", "how", "whose", "who"].contains($0) }) : !topic.isDisjoint(with: said) && !said.isEmpty { return words }
        }
        let reaction = short(withoutQuestions(words), sentences: 1, letters: 140)
        // What is long and off the topic is no reaction.
        return reaction.isEmpty || plain(reaction).count > 8 ? question : "\(reaction) \(ours)"
    }

    private static func sentences(_ text: String) -> [String] {
        text.split(whereSeparator: { ".!?".contains($0) }).map { plain(String($0)).joined(separator: " ") }.filter { $0.count > 6 }
    }

    private static func numbers(in text: String) -> Set<String> {
        Set(text.matches(of: /\d+/).map { String($0.output) })
    }
}
