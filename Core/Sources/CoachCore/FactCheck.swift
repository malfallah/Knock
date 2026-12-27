import Foundation

/// Something the person said that our own records can confirm or not. The
/// model finds it, and only the records judge it.
public enum Claim: Equatable, Sendable {
    /// "It's my first time today"
    case firstVisit
    /// "I only used it for 5 minutes"
    case minutesUsed(Int)
    /// "I left on time last time"
    case leftOnTime
}

/// What the gatekeeper holds against a sentence.
public struct Finding: Equatable, Sendable {
    public enum Kind: Sendable {
        /// Our records say something else.
        case untrue
        /// Only a feeling of the model, with its reason.
        case doubtful
    }

    public let kind: Kind
    public let said: String
    /// What our records show, or why it is doubted.
    public let because: String
}

enum FactCheck {
    /// Nil unless the claim is clear, the words are about exactly this app and
    /// this day, and the records leave no doubt. When unsure, the person is believed.
    static func check(_ claim: Claim?, reason: String, app: GatedApp, state: CoachState, now: Date) -> Finding? {
        guard let claim, !state.hasGaps else { return nil }
        let words = reason.lowercased().replacing("’", with: "'")
        let others = (state.apps + GatedApp.popular).filter { $0.id != app.id }.map(\.id)
        guard !others.contains(where: { has(#"\b\#(NSRegularExpression.escapedPattern(for: $0))\b"#, words) }),
            !has(#"\b(yesterday|since|except|besides|week|month|pass|passes|each)\b|\?"#, words)
        else { return nil }
        let use = state.use(of: app, now: now)
        let it = "(it|this|this app|\(NSRegularExpression.escapedPattern(for: app.id)))"
        /// Nothing may follow that changes the meaning.
        let end = #"( at all| yet)?( today)?( at all| yet)?(,? (i promise|i swear|really|honestly|trust me))?\s*([.,!;]|$)"#

        switch claim {
        case .firstVisit:
            let isSaid = has("first (time|visit) today" + end, words) && !has(#"\bnot\b|(is|was)n't"#, words)
                || has("(haven't|have not|didn't|did not) (open|opened|use|used|been on) \(it)" + end, words)
            guard isSaid, has(#"\btoday\b"#, words), use.visits >= 2 else { return nil }
            return Finding(kind: .untrue, said: "First time today", because: "\(use.visits) visits, \(minutes(use.seconds))")
        case .minutesUsed(let number):
            let start = "(used|spent|been on|was on)( \(it))?( for)?( only| just)?"
            guard number > 0, has("\(start) \(number) (min|mins|minute|minutes)( on \(it)| in there)?" + end, words),
                has(#"\btoday\b"#, words), !has(#"last time|this time|\bnot\b|n't"#, words),
                use.seconds > Double(number * 2 + 5) * 60
            else { return nil }
            return Finding(kind: .untrue, said: minutes(Double(number * 60)), because: "\(minutes(use.seconds)) today")
        case .leftOnTime:
            guard has("(left|finished|closed it|stopped|came out|was out) (on time|in time|early) (last time|earlier|before)" + end, words)
                || has("kept my word (last time|earlier|before)" + end, words),
                let last = state.lastPassOfToday, last.app == app.name, last.over > Rules.grace
            else { return nil }
            return Finding(kind: .untrue, said: "Left on time", because: "Stayed \(minutes(last.over)) too long")
        }
    }

    private static func has(_ pattern: String, _ text: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    static func minutes(_ seconds: TimeInterval) -> String {
        let number = max(1, Int((seconds / 60).rounded()))
        return "\(number) minute\(number == 1 ? "" : "s")"
    }
}
