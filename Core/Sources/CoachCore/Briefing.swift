import Foundation

/// The facts the model gets with every question. The app writes them, so they
/// are always right.
public enum Briefing {
    static let fullRecords = 6

    public static func text(
        for talk: Conversation, reason: String, state: CoachState, maxMinutes: Int, now: Moment
    ) -> String {
        var lines = ["Time: \(clock(now.date)). App: \(talk.app.name)."]
        lines.append(
            "The free time of today is used up. Left today: \(state.passesLeft) passes. "
                + "The most for this pass is \(maxMinutes) minutes."
        )
        if state.overstayedToday { lines.append("The person stayed too long in an app earlier today.") }

        let use = state.use(of: talk.app, now: now.date)
        if use.visits > 0, !state.hasNamelessUse {
            lines.append("Visits to this app today: \(use.visits), together \(FactCheck.minutes(use.seconds)).")
        }

        lines.append("")
        let earlier = state.checkIns.filter {
            // A pass that was never used is not worth mentioning.
            $0.id != talk.id && ($0.decision != .allowed || $0.passID != nil)
        }
        if earlier.isEmpty {
            lines.append("Nothing was asked before today.")
        } else {
            lines.append("Already asked today:")
            lines += memory(earlier, state: state)
        }

        if !talk.turns.isEmpty {
            lines.append("")
            lines.append("This conversation so far:")
            for turn in talk.turns {
                lines.append("Person: \(turn.reason)")
                if case .ask(let question) = turn.outcome { lines.append("You: \(question)") }
            }
        }
        lines.append("")
        lines.append("Person: \(Conversation.clean(reason))")
        lines.append(
            talk.turns.count < Rules.questions
                ? "You may ask one question, or decide."
                : "You must decide now: deny or allow."
        )
        return lines.joined(separator: "\n")
    }

    /// The newest records in full, and only counts for the older ones, because
    /// the model can read a limited amount of text.
    static func memory(_ all: [CheckInRecord], state: CoachState) -> [String] {
        let older = all.dropLast(fullRecords)
        var lines: [String] = []
        if !older.isEmpty {
            let allowed = older.count { $0.decision == .allowed }
            lines.append("- Before that: \(older.count) more requests, \(allowed) allowed.")
        }
        lines += all.suffix(fullRecords).map { line($0, pass: state.pass(for: $0)) }
        return lines
    }

    private static func line(_ record: CheckInRecord, pass: Pass?) -> String {
        let reasons = record.reasons.joined(separator: " / ")
        let result = switch record.decision {
        case .denied: "no"
        case .unfinished: "left without an answer"
        case .allowed:
            "allowed \(record.minutes) minutes"
                + (pass.map { $0.over > Rules.grace ? ", stayed too long" : ", left on time" } ?? "")
        }
        return "- \(clock(record.date)), \(record.app). Reason: \(reasons). Decision: \(result)."
    }

    private static func clock(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}
