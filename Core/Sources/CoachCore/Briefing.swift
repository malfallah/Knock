import Foundation

/// The facts the model gets with every question. The app writes them, so they
/// are always right.
public enum Briefing {
    static let fullRecords = 6
    /// The model can read a limited amount of text, and a talk can go on for long.
    static let fullTurns = 8

    public static func text(
        for talk: Conversation, reason: String, state: CoachState, maxMinutes: Int, now: Moment
    ) -> String {
        let user = state.settings.userName
        var lines = ["Your name: \(state.settings.keeperName).\(user.isEmpty ? "" : " The person's name: \(user).")"]
        lines.append("Time: \(clock(now.date)). App: \(talk.app.name).")
        lines.append(
            "The free time of today is used up. Left today: \(state.passesLeft) passes. "
                + "The most for this pass is \(maxMinutes) minutes."
        )
        if state.overstayedToday { lines.append("The person stayed too long in an app earlier today.") }

        let use = state.use(of: talk.app, now: now.date)
        if use.visits > 0, !state.hasGaps {
            lines.append("Visits to this app today: \(use.visits), together \(FactCheck.minutes(use.seconds)).")
        }

        lines.append("")
        // Told about every no, the model takes each new reason for a repeat.
        let earlier = state.checkIns.filter { $0.id != talk.id && $0.decision == .allowed && $0.passID != nil }
        if earlier.isEmpty {
            lines.append("No pass was used today.")
        } else {
            lines.append("Passes used today:")
            lines += memory(earlier, state: state)
        }

        if !talk.turns.isEmpty {
            lines.append("")
            lines.append("This conversation so far:")
            for turn in talk.turns.suffix(fullTurns) {
                lines.append("Person: \(turn.reason)")
                switch turn.outcome {
                case .ask(let question): lines.append("You: \(question)")
                case .deny(let reply): lines.append("You: No. \(reply)")
                case .allow: break
                }
            }
        }
        lines.append("")
        lines.append("Person: \(Conversation.clean(reason))")
        lines.append(
            talk.asked < Rules.questions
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
        if !older.isEmpty { lines.append("- Before that: \(older.count) more.") }
        lines += all.suffix(fullRecords).map { line($0, pass: state.pass(for: $0)) }
        return lines
    }

    private static func line(_ record: CheckInRecord, pass: Pass?) -> String {
        let reasons = record.reasons.suffix(3).map { $0.prefix(140) }.joined(separator: " / ")
        let result = pass.map { $0.over > Rules.grace ? ", stayed too long" : ", left on time" } ?? ""
        return "- \(clock(record.date)), \(record.app), \(record.minutes) minutes\(result). Reason: \(reasons)."
    }

    static func clock(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}
