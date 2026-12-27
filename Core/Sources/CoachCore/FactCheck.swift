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
    /// Nil unless the claim is clear, the words support it, and the records
    /// leave no doubt. When unsure, the person is believed.
    static func check(_ claim: Claim?, reason: String, app: GatedApp, state: CoachState, now: Date) -> Finding? {
        guard let claim, !state.hasNamelessUse else { return nil }
        let words = " " + reason.lowercased().replacing("’", with: "'") + " "
        let use = state.use(of: app, now: now)
        switch claim {
        case .firstVisit:
            let phrases = ["first time today", "first visit today", "haven't opened", "haven't used", "haven't been on",
                "didn't open", "not opened", "not used", "first time i open", "first time i'm opening"]
            guard phrases.contains(where: words.contains), !words.contains("since"), use.visits >= 2 else { return nil }
            return Finding(kind: .untrue, said: "First time today", because: "\(use.visits) visits, \(minutes(use.seconds))")
        case .minutesUsed(let number):
            let phrases = [" used ", " spent ", " been on ", " was on "]
            guard number > 0, words.contains(" \(number) "), phrases.contains(where: words.contains),
                use.seconds > Double(number * 2 + 5) * 60
            else { return nil }
            return Finding(kind: .untrue, said: minutes(Double(number * 60)), because: "\(minutes(use.seconds)) today")
        case .leftOnTime:
            let phrases = ["on time", "in time", "left early", "finished early", "kept my word"]
            guard phrases.contains(where: words.contains), let last = state.lastPassOfToday, last.over > Rules.grace
            else { return nil }
            return Finding(kind: .untrue, said: "Left on time", because: "Stayed \(minutes(last.over)) too long")
        }
    }

    static func minutes(_ seconds: TimeInterval) -> String {
        let number = max(1, Int((seconds / 60).rounded()))
        return "\(number) minute\(number == 1 ? "" : "s")"
    }
}
