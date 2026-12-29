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
            "You are \(state.settings.keeperName), at the door of \(talk.app.name)."
                + (user.isEmpty ? "" : " You talk to \(user).") + " It is \(clock(now)).",
            "", "The talk so far:",
        ]
        for old in talk.turns.dropLast().suffix(fullTurns) {
            lines.append("Person: \(old.reason)")
            switch old.outcome {
            case .ask(let words), .deny(let words), .allow(_, let words): lines.append("You: \(words)")
            }
        }
        lines += ["Person: \(turn.reason)", "", "What you do now: \(task(for: turn))", "Say it to them in your own words:"]
        return lines.joined(separator: "\n")
    }

    private static func task(for turn: Conversation.Turn) -> String {
        if let finding = turn.finding {
            let wrong = finding.kind == .untrue
                ? "What they said is not true. You saw: \(finding.because)." : "You doubt it: \(finding.because)"
            return switch turn.outcome {
            case .ask: "\(wrong) Tell them so, kindly but clearly, and ask what it is really for."
            default: "\(wrong) The door stays closed. Tell them to come back with the plain truth. Ask nothing."
            }
        }
        switch turn.outcome {
        case .ask where SmallTalk.kind(of: turn.reason) != nil:
            return "This is small talk. Answer exactly what they said, like a friend would. If it was a greeting, greet them back and ask what brings them here."
        case .ask(let question):
            return "The door stays closed for now, because you need to know more. React to what they said, then ask one question. It should find out this: \(question)"
        case .deny(let reason):
            return "The door stays closed. Tell them no and why, about what they said, and name one better thing to do right now. This is one way to see it: \(reason) Ask nothing."
        case .allow:
            return "You open the door for this one thing. Say something short and kind about it, and that they come back when it is done. Name no number, and ask nothing."
        }
    }
}

extension Conversation {
    /// Takes over the words of the model for the last answer, if they fit what was decided.
    /// Returns whether they did.
    @discardableResult
    public mutating func say(_ text: String) -> Bool {
        guard let turn = turns.last else { return false }
        var words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        words = words.replacing(/^(You|[A-Z]\w+( \w+)?):\s+/, with: "").trimmingCharacters(in: CharacterSet(charactersIn: "\"“” "))
        words = Self.short(words)
        guard words.count > 2, words.count < 200, words.contains(where: \.isLetter), !words.contains("Person:") else { return false }

        let old: String, outcome: Outcome
        let lower = words.lowercased().replacing("’", with: "'")
        let opens = lower.contains(/\b(go ahead|come (on |right )?in|go (on )?in|the door is open|i'll (open|let you)|i will (open|let you)|i'm opening|you may enter|enjoy)\b/)
        switch turn.outcome {
        case .ask(let question):
            old = question
            let isTalk = turn.finding == nil && SmallTalk.kind(of: turn.reason) != nil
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
        let known = Self.numbers(in: ([old, turn.finding?.because ?? "", turn.finding?.said ?? ""] + turns.map(\.reason)).joined(separator: " "))
        guard Self.numbers(in: words).isSubset(of: known) else { return false }
        let isRepeat = old.hasPrefix("You had a pass"), remembers = Answer(decision: .ask, minutes: 0, reply: words).claimsRepeat
        guard isRepeat || !remembers else { return false }
        turns[turns.count - 1] = Turn(reason: turn.reason, outcome: outcome, finding: turn.finding)
        return true
    }

    private static func numbers(in text: String) -> Set<String> {
        Set(text.matches(of: /\d+/).map { String($0.output) })
    }
}
