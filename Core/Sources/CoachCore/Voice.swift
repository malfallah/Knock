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

    /// The chat with what the model has to answer now. Nil before the first message.
    public static func chat(for talk: Conversation, state: CoachState, now: Date) -> ChatPrompt? {
        guard let turn = talk.turns.last else { return nil }
        let user = state.settings.userName, app = talk.app.name
        let use = state.use(of: talk.app, now: now)
        var facts = [
            "It is \(clock(now)) on \(now.formatted(.dateTime.weekday(.wide).month(.wide).day().year())).",
            "They want to open \(app). Its door is closed, because they have no free time left today.",
            "You open it when they tell you the one thing they want to do there, like answering a friend. Passes left today: \(state.passesLeft), each for \(Rules.longestPass) minutes at most.",
            "You began this chat with: \(opening(app: talk.app, state: state))",
        ]
        if !user.isEmpty { facts.insert("Their name is \(user).", at: 1) }
        if use.visits > 0, !state.hasGaps {
            facts.append("They opened \(app) \(use.visits) times today, together \(FactCheck.minutes(use.seconds)).")
        }
        let instructions = """
            You are \(state.settings.keeperName), the doorkeeper of the apps on this person's iPhone. You chat \
            with them like a good chat assistant: friendly, attentive and to the point.

            First answer what they just said. If they ask something, on any topic, give the \
            answer directly and shortly. If you do not know it, say so. After that, when it \
            fits, lead them back to what you are here for: what they need from \(app) right now.

            Write one to three short sentences in plain, everyday words, like a text message. \
            No lists, no emoji, no riddles, no nicknames. Greet only when they greet you. Do \
            not repeat yourself, and do not guess what they feel. Never say that they lie, \
            unless it is written below. Never judge how clear their words are, and never propose \
            what they could do in the app.

            What you know:
            \(facts.map { "- \($0)" }.joined(separator: "\n"))

            What is decided about their last message:
            \(task(for: turn, app: app))
            """
        return ChatPrompt(
            instructions: instructions,
            history: talk.turns.dropLast().suffix(fullTurns).map { ($0.reason, $0.words) },
            message: turn.reason
        )
    }

    private static func task(for turn: Conversation.Turn, app: String) -> String {
        if let finding = turn.finding {
            let wrong = finding.kind == .untrue
                ? "The door stays closed. What they said is not true. You saw: \(finding.because)."
                : "The door stays closed. You are not sure it is true: \(finding.because)"
            return "\(wrong) Say so kindly, and ask what it is really for."
        }
        switch turn.outcome {
        case .ask where turn.isTalk:
            return "Nothing is decided. They are only talking to you, so just answer them. The door stays closed for now."
        case .ask(let question):
            return "The door stays closed for now, because you want to know: \(question) React to what they said, and ask that in your own words."
        case .deny(let reason):
            return "The door stays closed for this. Tell them kindly, and say: \(reason) They were honest, so do not blame them."
        case .allow(let minutes, _):
            return "You open the door for this, for \(minutes) minutes. Tell them, and wish them well with it. Ask nothing."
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
        words = Self.short(words, sentences: 3, letters: 320)
        words = words.prefix(1).uppercased() + words.dropFirst()
        guard words.count > 1, words.contains(where: \.isLetter), !words.contains("Them:"), Self.isPlain(words) else { return false }

        let old = turn.words, outcome: Outcome
        let lower = words.lowercased().replacing("’", with: "'")
        // Nobody is called a liar without a finding, and no sentence comes twice.
        guard turn.finding != nil || !lower.contains(/\b(lying|lies?|liar|truth|pretending|excuses?|nonsense|made up)\b/) else { return false }
        let before = turns.dropLast().flatMap { Self.sentences($0.words) }
        guard Set(before).isDisjoint(with: Self.sentences(words)) else { return false }
        let opens = lower.contains(/\b(go ahead|come (on |right )?in|go (on )?in|the door is open|i'll (open|let you)|i will (open|let you)|i'm opening|you may enter|you can (open|go in|have)|(i'll|i will|i can) give you|you've got \d+|here are \d+)\b/)
        switch turn.outcome {
        case .ask:
            let isTalk = turn.isTalk
            let asked = turns.dropLast().compactMap { if case .ask(let old) = $0.outcome { old } else { nil } }
            guard !opens, isTalk || words.contains("?") || lower.contains("tell me"), isTalk || !asked.contains(where: { Self.isSameQuestion($0, words) }) else { return false }
            outcome = .ask(words)
        case .deny:
            guard !opens else { return false }
            outcome = .deny(words)
        case .allow(let minutes, _):
            guard !words.contains("?"), !lower.contains(/\b(can't|cannot|can not|won't open|stays (closed|shut)|not now|denied|sorry)\b/) else { return false }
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

    private static func sentences(_ text: String) -> [String] {
        text.split(whereSeparator: { ".!?".contains($0) }).map { plain(String($0)).joined(separator: " ") }.filter { $0.count > 6 }
    }

    private static func numbers(in text: String) -> Set<String> {
        Set(text.matches(of: /\d+/).map { String($0.output) })
    }
}
