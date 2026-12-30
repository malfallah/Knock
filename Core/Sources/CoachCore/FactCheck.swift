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
    static func check(
        _ claim: Claim?, reason: String, app: GatedApp, state: CoachState, now: Date, calendar: Calendar = .current
    ) -> Finding? {
        guard let claim, !state.hasGaps else { return nil }
        // After midnight our day is still the one before, and "today" could be either.
        guard let start = state.dayStart, calendar.isDate(start, inSameDayAs: now) else { return nil }
        let words = reason.lowercased().replacing("’", with: "'").replacing(/\s+([,.;!])/) { $0.output.1 }
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let others = (state.apps + GatedApp.popular).filter { $0.id != app.id }.map(\.id)
        guard !others.contains(where: { has(#"\b\#(NSRegularExpression.escapedPattern(for: $0))\b"#, words) }),
            !has(#"\b(yesterday|since|except|besides|week|month|pass|passes|each)\b|\?"#, words)
        else { return nil }
        let use = state.use(of: app, now: now)
        let name = "(this app|\(NSRegularExpression.escapedPattern(for: app.id)))"
        /// It must be the last thing said: whatever follows could take it back.
        let end = #"( at all| yet)?([.,!]? (i promise|i swear|really|honestly|trust me))?\s*[.!]*$"#
        /// Only the first words can say "it" and mean the app. Later, "it" may be anything.
        let filler = "((ok|okay|hey|hi|but|so|and|well|honestly|really|please|today|i swear|i promise),? )*"
        let first = "^" + filler
        let anySentence = "(^|[.!;] *)" + filler
        func says(_ pattern: (_ app: String) -> String) -> Bool {
            has(first + pattern("(it|\(name))"), words) || has(anySentence + pattern(name), words)
        }

        switch claim {
        case .firstVisit:
            let isSaid = has(first + "((it's|its|it is|this is) )?(literally |really |only )?(my |the )?(very )?first (time|visit)( (opening|using|on) (it|\(name)))? today" + end, words)
            if isSaid {
                guard use.visits >= 2 else { return nil }
                return Finding(kind: .untrue, said: "First time today", because: "\(use.visits) visits, \(minutes(use.seconds))")
            }
            // A wish before or after does not take it back: "I haven't used it, I want 5 minutes"
            let time = #"(for )?(\d{1,3}|a few|some|five|ten) (more )?(min|mins|minute|minutes)"#
            let open = "(open|use|watch) (it|\(name))( \(time))?"
            let wish = "((so|and|but|please) )*(((can|could|may) i|let me|i (just |only )?(want to|need to|wanna)) (please )?(just )?\(open)"
                + "|((can|could|may) i (please )?(just )?(get|have)|i (just |only )?(want|need)|give me|let me have|just|only) (just |only )?\(time))( please| now)*"
            let before = "(\(wish)[,.;!]? ((because|cause|cuz|coz|cz|bc|as) )?)?"
            let after = "([,.;!]? \(wish))?"
            let not = "(i|i've|ive|i have) (haven't|havent|have not|didn't|didnt|did not|never|have never) (even )?"
            let isDenied = says { before + not + "(open|opened|use|used|been on|was on|touch|touched) \($0)( at all| yet| once)? today" + after + end }
                // "It" could be a video or a message here.
                || has(first + before + not + "(watch|watched|check|checked|visit|visited) \(name)( at all| yet| once)? (today|yet)" + after + end, words)
                || has(first + before + not + "(use|used) (it|\(name))( at all)? yet" + after + end, words)
                || has(first + "\(wish)[,.;!]? ((because|cause|cuz|coz|cz|bc|as) )?" + not.dropLast("(even )?".count) + "(today|yet)" + end, words)
            // A short look by mistake is not worth a word.
            guard isDenied, use.visits >= 2 || use.visits == 1 && use.seconds >= 180 else { return nil }
            return Finding(kind: .untrue, said: "Not used today", because: "\(minutes(use.seconds)) today")
        case .minutesUsed(let number):
            let i = "i('ve| have)?( only| just)? "
            let amount = "(for )?(only |just )?\(number) (min|mins|minute|minutes)"
            let isSaid = says { i + "(used|been on|was on|was only on|was just on) \($0) \(amount) today" + end }
                || says { i + "(used|spent|been|was) \(amount) (on|in|using) \($0) today" + end }
                || says { i + "(used|spent) \(amount) today (on|in) \($0)" + end }
                // "Today, I only used it for 5 minutes"
                || has(first + "today,? " + i + "(used|been on|was on) (it|\(name)) \(amount)" + end, words)
            guard number > 0, isSaid, use.seconds > Double(number * 2 + 5) * 60 else { return nil }
            return Finding(kind: .untrue, said: minutes(Double(number * 60)), because: "\(minutes(use.seconds)) today")
        case .leftOnTime:
            func left(_ when: String) -> Bool {
                has(anySentence + "i (left|finished|closed it|stopped|came out|was out) (on time|in time|early) " + when + end, words)
                    || has(anySentence + "i kept my word " + when + end, words)
            }
            let passes = state.passesOfToday.filter { $0.end <= now }
            guard let last = passes.last, last.app == app.name, last.over > Rules.grace,
                // "Earlier" is true if it was true once.
                left("last time") || left("(earlier|before)") && !passes.contains(where: { $0.over <= Rules.grace })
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
