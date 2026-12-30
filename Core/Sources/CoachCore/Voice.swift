import Foundation

/// What was decided is one thing, how it is said another. The rules decide, and the
/// model finds the words, so it is a real talk. The text of the rules is only what is
/// said when there is no model, or when its words would not fit the decision.
extension Briefing {
    /// What the model has to say now, with all it needs to know. Nil before the first answer.
    public static func voice(for talk: Conversation, state: CoachState, now: Date) -> String? {
        guard let turn = talk.turns.last else { return nil }
        let user = state.settings.userName
        var lines = [
            "Facts: It is \(clock(now)). The app is \(talk.app.name)."
                + (user.isEmpty ? "" : " Their name is \(user).")
                + " The free time of today is used up. Passes left today: \(state.passesLeft).",
            "", "The chat so far:",
        ]
        for old in talk.turns.dropLast().suffix(fullTurns) {
            lines.append("Them: \(old.reason)")
            switch old.outcome {
            case .ask(let words), .deny(let words), .allow(_, let words): lines.append("You: \(words)")
            }
        }
        lines += ["Them: \(turn.reason)", "", "Your next message: \(task(for: turn))"]
        return lines.joined(separator: "\n")
    }

    private static func task(for turn: Conversation.Turn) -> String {
        if let finding = turn.finding {
            let wrong = finding.kind == .untrue
                ? "What they said is not true, because you saw: \(finding.because)." : "You are not sure it is true: \(finding.because)"
            return switch turn.outcome {
            case .ask: "\(wrong) Say so kindly, and ask what it is really for."
            default: "\(wrong) Say that the door stays closed until they tell you plainly. Ask nothing."
            }
        }
        switch turn.outcome {
        case .ask where turn.isTalk:
            return switch SmallTalk.kind(of: turn.reason) {
            case .hello: "Greet them back, and ask what they need."
            case .time: "Tell them the time from the facts."
            case .what: "They did not understand your last message. Say it again in simpler words: you need to know the one thing they want to do in the app."
            case .why: "Answer why: the free time of today is used up, and only one clear thing to do opens the door now."
            default: "They are only talking to you. Answer what they said or asked, simply and truthfully. Use the facts if they help."
            }
        case .ask(let question):
            return "You cannot open the door yet. Ask them this in your own simple words, fitting to what they said: \(question)"
        case .deny(let reason):
            return "Tell them kindly that you will not open the door for this. The reason: \(reason) Suggest one small thing to do instead. They were honest, so do not blame them. Ask nothing."
        case .allow:
            return "You open the door for this. Wish them well with it, and say to come back when it is done. Name no number, and ask nothing."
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
        if turns.count > 1, SmallTalk.kind(of: turn.reason) != .hello {
            words = words.replacing(/^([Gg]ood )?([Mm]orning|[Aa]fternoon|[Ee]vening|Hi|Hey|Hello)( there)?(,? [A-Z]\w+)?[,.!]\s+/, with: "")
        }
        // The screen says "Not now" already.
        if case .deny = turn.outcome { words = words.replacing(/^(?i)(no|nope|not now|sorry)[,.!]\s+/, with: "") }
        words = Self.short(words)
        words = words.prefix(1).uppercased() + words.dropFirst()
        guard words.count > 2, words.count < 200, words.contains(where: \.isLetter), !words.contains("Them:"), Self.isPlain(words) else { return false }

        let old: String, outcome: Outcome
        let lower = words.lowercased().replacing("’", with: "'")
        // Nobody is called a liar without a finding, and no sentence comes twice.
        guard turn.finding != nil || !lower.contains(/\b(lying|lies?|liar|truth|honest(ly)?|pretend\w*|excuses?|nonsense|made up)\b/) else { return false }
        let before = turns.dropLast().flatMap { old -> [String] in
            switch old.outcome { case .ask(let text), .deny(let text), .allow(_, let text): Self.sentences(text) }
        }
        guard Set(before).isDisjoint(with: Self.sentences(words)) else { return false }
        let opens = lower.contains(/\b(go ahead|come (on |right )?in|go (on )?in|the door is open|i'll (open|let you)|i will (open|let you)|i'm opening|you may enter|enjoy)\b/)
        switch turn.outcome {
        case .ask(let question):
            old = question
            let isTalk = turn.isTalk
            let asked = turns.dropLast().compactMap { if case .ask(let old) = $0.outcome { old } else { nil } }
            guard !opens, isTalk || words.contains("?"), isTalk || !asked.contains(where: { Self.isSameQuestion($0, words) }) else { return false }
            outcome = .ask(words)
        case .deny(let reply):
            old = reply
            words = Self.withoutQuestions(words)
            guard !opens, words.count > 2 else { return false }
            outcome = .deny(words)
        case .allow(let minutes, let reply):
            old = reply
            guard !words.contains("?"), !lower.contains(/\b(can't|cannot|can not|won't open|stays (closed|shut)|not now|denied|sorry)\b/) else { return false }
            outcome = .allow(minutes: minutes, words)
        }
        // It may only name numbers that are known, and never claim to remember what it cannot know.
        // In a talk that includes the facts, like the time.
        let known = Self.numbers(in: ([old, turn.isTalk ? facts : "", turn.finding?.because ?? "", turn.finding?.said ?? ""] + turns.map(\.reason)).joined(separator: " "))
        guard Self.numbers(in: words).isSubset(of: known) else { return false }
        let isRepeat = old.hasPrefix("You had a pass"), remembers = Answer(decision: .ask, minutes: 0, reply: words).claimsRepeat
        guard isRepeat || !remembers else { return false }
        turns[turns.count - 1] = Turn(reason: turn.reason, outcome: outcome, finding: turn.finding, isTalk: turn.isTalk)
        return true
    }

    /// Small models like to sound clever. Knox talks plainly.
    private static func isPlain(_ words: String) -> Bool {
        !words.lowercased().contains(/\b(huh|buddy|pal|champ|sport|chasing|weaving|lining up|the angle|what's the story|spill|scoop|quest|vibes?|as an ai|language model)\b/)
    }

    private static func sentences(_ text: String) -> [String] {
        text.split(whereSeparator: { ".!?".contains($0) }).map { plain(String($0)).joined(separator: " ") }.filter { $0.count > 6 }
    }

    private static func numbers(in text: String) -> Set<String> {
        Set(text.matches(of: /\d+/).map { String($0.output) })
    }
}
