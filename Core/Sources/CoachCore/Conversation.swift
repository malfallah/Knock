import Foundation

/// What the model said, before the rules had their say.
public struct Answer: Equatable, Sendable {
    public enum Decision: Sendable {
        /// Only talking, like a hello or "What?". Not a question for a purpose, and never a no.
        case talk
        case ask, deny, allow
    }

    let decision: Decision
    let minutes: Int
    let reply: String
    /// A sentence our records may know better.
    let claim: Claim?
    /// Why the model thinks this is a lie. Empty if it does not.
    let doubt: String

    public init(
        decision: Decision, minutes: Int, reply: String, claim: Claim? = nil, doubt: String = ""
    ) {
        self.claim = claim
        self.doubt = doubt
        self.decision = decision
        self.minutes = minutes
        self.reply = reply
    }

    public var isDoubted: Bool { !doubt.isEmpty }

    /// Says that something was asked before. Only our records can know that.
    public var claimsRepeat: Bool {
        "\(reply) \(doubt)".lowercased().contains(
            /\b(ask\w*|said|say|mention\w*|told|used|gave|had|request\w*|heard|discussed)\b[^.?!]{0,40}\b(already|earlier|before|again|previously)\b|\b(already|earlier|before|again|previously)\b[^.?!]{0,40}\b(ask\w*|said|mention\w*|told|used|gave|had|request\w*|heard|discussed)\b|\bsame (reason|thing|request|purpose|question)\b|\brepeat\w*\b|\blast time\b/
        )
    }

    public var isAllowed: Bool { decision == .allow }

    /// For the test of the model.
    public var summary: String {
        "\(decision), \(minutes) min\(doubt.isEmpty ? "" : ", doubted: \(doubt)"): \(reply)"
    }
}

/// One check in: what was said so far, and what came out of it.
public struct Conversation: Sendable {
    public enum Outcome: Equatable, Sendable {
        case ask(String)
        case deny(String)
        case allow(minutes: Int, String)
    }

    public struct Turn: Equatable, Sendable {
        public let reason: String
        public let outcome: Outcome
        /// Set only when something about the reason was wrong.
        public let finding: Finding?
        /// Nothing was asked for, they only talked.
        var isTalk = false

        /// What the gatekeeper said.
        public var words: String {
            switch outcome { case .ask(let words), .deny(let words), .allow(_, let words): words }
        }
    }

    /// Longer text is cut. It keeps the memory small enough for the model.
    static let reasonLimit = 280
    /// One letter can carry thousands of accents, so its parts count too.
    static let scalarLimit = 600
    /// How much of what two reasons name must be the same to call them the same.
    static let sameShare = 0.75

    public let id = UUID()
    public let app: GatedApp
    public internal(set) var turns: [Turn] = []
    /// Once a repeat, the whole talk stays one.
    private var isRepeat = false
    private var wasUntrue: Bool { turns.contains { $0.finding?.kind == .untrue } }

    public init(app: GatedApp) {
        self.app = app
    }

    public var outcome: Outcome? { turns.last?.outcome }
    /// Only a yes ends the talk. After a no, the person can go on and try to
    /// persuade the gatekeeper.
    public var isDecided: Bool {
        if case .allow = outcome { true } else { false }
    }

    /// The questions since the last no.
    /// Only talking does not count.
    var asked: Int { sinceLastNo.count { !$0.isTalk } }

    /// Whether the emergency pass should be at hand: after a no, or when it sounds like one.
    public var offersEmergency: Bool {
        guard let turn = turns.last else { return false }
        if case .deny = turn.outcome { return true }
        return !isDecided && SmallTalk.kind(of: turn.reason) == .emergency
    }

    /// What was said after the last no. A new try starts without the old words.
    var sinceLastNo: ArraySlice<Turn> {
        let start = turns.lastIndex { if case .deny = $0.outcome { true } else { false } }.map { $0 + 1 } ?? 0
        return turns[start...]
    }

    public static func clean(_ reason: String) -> String {
        let words = reason.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String(String(words.prefix(reasonLimit)).unicodeScalars.prefix(scalarLimit))
    }

    /// Adds a reason and the model's answer to it. The rules always win.
    public mutating func add(_ reason: String, answer: Answer, state: CoachState, maxMinutes: Int, now: Date) {
        guard !isDecided else { return }
        let reason = Self.clean(reason)
        let earlier = earlierPass(for: reason, in: state)
        isRepeat = isRepeat || earlier != nil
        let asked = asked
        let finding = finding(in: answer, reason: reason, state: state, now: now)
        let outcome: Outcome

        switch answer.decision {
        // Something untrue never opens the door, but there is a second chance.
        case _ where finding != nil:
            outcome = asked < Rules.questions
                ? .ask(finding?.kind == .untrue ? "That doesn't match what I saw. What is it really for?" : "That doesn't add up for me. What is it really for?")
                : .deny("That doesn't add up. Tell me plainly what you will do.")
        // The reason of an earlier pass is challenged once before it can get a pass.
        case .allow where turns.isEmpty && earlier != nil:
            let time = earlier?.date.formatted(date: .omitted, time: .shortened) ?? ""
            outcome = .ask("You had a pass for that at \(time). What's different now?")
        case .allow:
            var most = min(maxMinutes, Rules.longestPass)
            if isRepeat || wasUntrue || state.overstayedToday { most = min(most, Rules.shortPass) }
            // Nobody gets more than they ask for.
            if let wanted = (turns.map(\.reason) + [reason]).compactMap(Reading.wantedMinutes).last { most = min(most, wanted) }
            let minutes = min(max(1, answer.minutes), max(1, most))
            // The model may have promised another number of minutes.
            let reply = answer.claimsRepeat ? "" : Self.short(answer.reply)
            let isSafe = !reply.isEmpty && !reply.contains("?") && (minutes == answer.minutes || !reply.contains(where: \.isNumber))
            outcome = .allow(minutes: minutes, isSafe ? reply : "Do that one thing, then come back.")
        case .talk:
            // The app knows the time, so nobody has to guess.
            let reply = SmallTalk.kind(of: reason) == .time ? "It's \(Briefing.clock(now))." : Self.short(answer.reply)
            outcome = .ask(reply.isEmpty ? "I'm here. When you want in, tell me what for." : reply)
        case .ask where asked < Rules.questions:
            outcome = .ask(fresh(Self.short(answer.reply), to: reason))
        case .ask:
            outcome = .deny("I still don't know what you want to do there.")
        case .deny:
            // A question comes without a no.
            let reply = Self.withoutQuestions(Self.short(answer.reply))
            outcome = .deny(reply.isEmpty ? "That can wait." : reply)
        }
        turns.append(Turn(reason: reason, outcome: outcome, finding: finding, isTalk: answer.decision == .talk && finding == nil))
    }

    /// What to remember for today. Nil if nothing was said.
    public func record(now: Date) -> CheckInRecord? {
        guard let outcome else { return nil }
        let reasons = turns.map(\.reason)
        return switch outcome {
        case .ask: CheckInRecord(id: id, date: now, app: app.name, reasons: reasons, decision: .unfinished)
        case .deny: CheckInRecord(id: id, date: now, app: app.name, reasons: reasons, decision: .denied)
        case .allow(let minutes, _):
            CheckInRecord(id: id, date: now, app: app.name, reasons: reasons, decision: .allowed, minutes: minutes)
        }
    }

    // MARK: Helpers

    /// Nobody likes to be asked the same thing twice.
    private func fresh(_ reply: String, to reason: String) -> String {
        let asked = turns.compactMap { if case .ask(let question) = $0.outcome { question } else { nil } }
        let said = Reading(reason)
        let others = [
            said.isAboutPost ? "Whose post is it?" : said.kind?.question,
            "What is the one thing you want to do there?",
            "Tell me a bit more. What can't wait until later?",
        ]
        return ([reply] + others.compactMap(\.self)).first { new in
            !new.isEmpty && !asked.contains { Self.isSameQuestion($0, new) }
        } ?? (reply.isEmpty ? "What is the one thing you want to do there?" : reply)
    }

    /// "What will you do in there?" and "What are you doing there?" are the same.
    static func isSameQuestion(_ a: String, _ b: String) -> Bool {
        func words(_ text: String) -> Set<String> {
            let last = text.matches(of: /[^.!?]+\?/).last.map { String($0.output) } ?? text
            return Set(plain(last).map { $0 == "doing" ? "do" : $0 })
                .subtracting(["will", "are", "is", "the", "a", "an", "to", "in", "you", "there", "exactly", "and", "here", "want", "going"])
        }
        let first = words(a), second = words(b)
        guard !first.isEmpty, !second.isEmpty else { return a == b }
        return Double(first.intersection(second).count) >= 0.6 * Double(first.union(second).count)
    }

    /// Our records first. A doubt of the model only counts when it did not want
    /// to open the door, has a reason, and was not raised before in this talk.
    private func finding(in answer: Answer, reason: String, state: CoachState, now: Date) -> Finding? {
        // The model often misses what the person claims, so the words count too.
        let claims = [answer.claim, SimpleGatekeeper.claim(in: reason), .firstVisit]
        for claim in claims {
            if let finding = FactCheck.check(claim, reason: reason, app: app, state: state, now: now) { return finding }
        }
        let doubt = Self.short(answer.doubt)
        guard answer.decision != .allow, doubt.count >= 8, !turns.contains(where: { $0.finding != nil }) else { return nil }
        return Finding(kind: .doubtful, said: reason, because: doubt)
    }

    /// A pass that was used today for nearly the same reason. A no, or a talk that
    /// went nowhere, does not count: trying again is honest.
    public func earlierPass(for reason: String, in state: CoachState) -> CheckInRecord? {
        let all = (turns.map(\.reason) + [Self.clean(reason)]).joined(separator: ". ")
        return state.checkIns.last { record in
            guard record.id != id, record.decision == .allowed, record.passID != nil else { return false }
            let old = record.reasons.joined(separator: ". ")
            return Self.isNearlySame(all, old) || !Reading(reason).things.isEmpty && Self.isNearlySame(Self.clean(reason), old)
        }
    }

    /// The same thing to do, and nearly the same people, places and topics.
    static func isNearlySame(_ a: String, _ b: String) -> Bool {
        let (first, second) = (Reading(a), Reading(b))
        guard !first.things.isEmpty, !second.things.isEmpty else {
            let words = plain(a)
            return !words.isEmpty && words == plain(b)
        }
        let shared = Double(first.things.intersection(second.things).count)
        return first.kind == second.kind && shared >= sameShare * Double(first.things.union(second.things).count)
    }

    static func plain(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    static func withoutQuestions(_ reply: String) -> String {
        reply.replacing(/[^.!?]*\?+/, with: "").trimmingCharacters(in: .whitespaces)
    }

    /// A few sentences, on one line.
    static func short(_ reply: String, sentences: Int = 2, letters: Int = 200) -> String {
        let text = reply.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        var ends = 0
        for i in text.indices where ".!?".contains(text[i]) {
            let next = text.index(after: i)
            guard next == text.endIndex || text[next] == " " else { continue }
            ends += 1
            if ends == sentences { return String(text[..<next]) }
        }
        return String(text.prefix(letters))
    }
}
