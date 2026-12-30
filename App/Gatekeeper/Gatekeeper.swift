import CoachCore
import Foundation
import FoundationModels

/// The fixed shape of every answer.
@Generable
struct Verdict: Equatable {
    @Generable
    enum Decision: Equatable { case talk, ask, deny, allow }

    var decision: Decision
    @Guide(description: "Minutes allowed. 0 unless the decision is allow", .range(0...10))
    var minutes: Int
    @Generable
    enum Said: Equatable { case nothing, firstVisitToday, minutesUsedToday, leftOnTimeBefore }

    @Guide(description: "What the person says about their own use of the app today. Usually nothing")
    var said: Said
    @Guide(description: "The minutes the person says they used. 0 if they did not say", .range(0...600))
    var saidMinutes: Int
    @Guide(description: "Why this must be a lie, in one short sentence to the person. Empty if it could be true")
    var doubt: String
    @Guide(description: "One or two short sentences said to the person")
    var reply: String

    var answer: Answer {
        let decision: Answer.Decision = switch decision {
        case .talk: .talk
        case .ask: .ask
        case .deny: .deny
        case .allow: .allow
        }
        let claim: Claim? = switch said {
        case .nothing: nil
        case .firstVisitToday: .firstVisit
        case .minutesUsedToday: .minutesUsed(saidMinutes)
        case .leftOnTimeBefore: .leftOnTime
        }
        return Answer(
            decision: decision, minutes: minutes, reply: reply, claim: claim, doubt: doubt
        )
    }
}

/// Asks the on-device model, or decides by simple rules without it. Nothing
/// leaves the phone.
enum Gatekeeper {
    struct Slow: Error {}

    /// Why the plain words had to stay the last time, for the chat test.
    @MainActor static var lastProblem: String?

    /// Whether the last words came from the model, also when it said the plain ones.
    @MainActor static var hasSpoken = false

    /// The model leads the chat, knowing what was decided. Without it, or when its words
    /// do not fit, the plain ones stay.
    static func speak(in talk: Conversation, state: CoachState, now: Moment) async -> Conversation {
        await MainActor.run { (lastProblem, hasSpoken) = (nil, false) }
        guard !isScripted, !usesRules, problem == nil,
            let prompt = Briefing.chat(for: talk, state: state, now: now.date) else { return talk }
        var spoken = talk
        do {
            // Its words differ more each time, so another try can fit. Nobody waits long for it.
            let start = Date.now
            for warmth in [0.4, 0.7, 0.9] where Date.now.timeIntervalSince(start) < 6 {
                let words = try await firstAnswer(within: 8) {
                    try await LanguageModelSession(transcript: transcript(of: prompt)).respond(
                        to: prompt.message,
                        options: GenerationOptions(samplingMode: .random(probabilityThreshold: 0.9), temperature: warmth)
                    ).content
                }
                let fits = spoken.say(words, facts: prompt.instructions)
                await MainActor.run { (lastProblem, hasSpoken) = (fits ? nil : "did not fit: \(words.prefix(120))", fits) }
                await CoachStore.shared.note("\(fits ? "Said" : "Did not fit"): \(words.prefix(160))")
                if fits { break }
            }
        } catch {
            await MainActor.run { lastProblem = "\(error)" }
            if !Task.isCancelled { await CoachStore.shared.note("No words from the model, the plain ones stay: \(error)") }
        }
        return spoken
    }

    /// The real chat, message by message, as the model expects it. It holds the words that
    /// were shown, also where the plain ones were taken.
    private static func transcript(of prompt: ChatPrompt) -> Transcript {
        func text(_ words: String) -> [Transcript.Segment] { [.text(Transcript.TextSegment(id: UUID().uuidString, content: words))] }
        var entries: [Transcript.Entry] = [
            .instructions(Transcript.Instructions(id: UUID().uuidString, segments: text(prompt.instructions), toolDefinitions: [])),
        ]
        for (them, you) in prompt.history {
            entries.append(.prompt(Transcript.Prompt(id: UUID().uuidString, segments: text(them), options: GenerationOptions(), responseFormat: nil)))
            entries.append(.response(Transcript.Response(id: UUID().uuidString, assetIDs: [], segments: text(you))))
        }
        return Transcript(entries: entries)
    }

    /// Why the model cannot be used right now, or nil if it is ready.
    static var problem: String? {
        switch SystemLanguageModel.default.availability {
        case .available: nil
        case .unavailable(.appleIntelligenceNotEnabled): "Knox uses simple rules. Turn on Apple Intelligence in Settings for a smarter talk"
        case .unavailable(.deviceNotEligible): "Knox uses simple rules, because this iPhone has no Apple Intelligence"
        case .unavailable(.modelNotReady): "Knox uses simple rules until the model is downloaded"
        case .unavailable(let other): "Knox uses simple rules. The model is not available: \(other)"
        }
    }

    /// Loads the model while the person types.
    static func warmUp() {
        guard problem == nil else { return }
        LanguageModelSession(instructions: Briefing.judging).prewarm()
    }

    /// Always has an answer: without the model, the simple rules give it.
    static func judge(
        _ reason: String, in talk: Conversation, state: CoachState, maxMinutes: Int, now: Moment
    ) async -> Answer {
        // "Hi" needs no judgement, only a hello. The model says it.
        if let hello = SimpleGatekeeper.smallTalk(reason, in: talk, state: state) { return hello }
        if isScripted || !usesRules && problem == nil {
            do {
                let answer = try await askModel(reason, in: talk, state: state, maxMinutes: maxMinutes, now: now)
                await CoachStore.shared.note("The model said: \(answer.summary)")
                let checked = SimpleGatekeeper.check(answer, to: reason, in: talk, state: state)
                if checked != answer { await CoachStore.shared.note("Simple rules said: \(checked.summary)") }
                return checked
            } catch {
                // The talk was closed.
                if Task.isCancelled { return Answer(decision: .ask, minutes: 0, reply: "") }
                await CoachStore.shared.note("The model could not answer, simple rules did: \(error)")
            }
        }
        return SimpleGatekeeper.judge(reason, in: talk, state: state)
    }

    /// Gives up after a while. A task group would still wait for a model that
    /// hangs and does not notice that it was cancelled.
    private static func firstAnswer<T: Sendable>(
        within seconds: Int = 20, _ ask: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        let (answers, answered) = AsyncStream.makeStream(of: Result<T, any Error>.self)
        let work = Task {
            do { answered.yield(.success(try await ask())) } catch { answered.yield(.failure(error)) }
        }
        let limit = Task {
            try await Task.sleep(for: .seconds(seconds))
            answered.yield(.failure(Slow()))
        }
        defer {
            work.cancel()
            limit.cancel()
            answered.finish()
        }
        for await answer in answers { return try answer.get() }
        throw CancellationError()
    }

    /// The walkthrough must not depend on whether its simulator has the model.
    private static var usesRules: Bool {
        #if DEBUG
        Switches["COACH_RULES"] != nil
        #else
        false
        #endif
    }

    private static var isScripted: Bool {
        #if DEBUG
        Switches["COACH_SCRIPT"] != nil
        #else
        false
        #endif
    }

    /// Throws when the model cannot answer. A reason the model refuses to read
    /// is not such a case: it gets a question, so it is never a way in.
    static func askModel(
        _ reason: String, in talk: Conversation, state: CoachState, maxMinutes: Int, now: Moment
    ) async throws -> Answer {
        #if DEBUG
        if let answer = Switches.answer(to: reason) { return answer }
        #endif
        let prompt = Briefing.text(for: talk, reason: reason, state: state, maxMinutes: maxMinutes, now: now)
        do {
            return try await firstAnswer {
                try await LanguageModelSession(instructions: Briefing.judging).respond(
                    to: prompt,
                    generating: Verdict.self,
                    options: GenerationOptions(samplingMode: .greedy)
                ).content.answer
            }
        } catch let error as LanguageModelError {
            let question: String
            switch error {
            case .refusal, .guardrailViolation, .unsupportedTranscriptContent:
                question = "I can't work with that. Say plainly what you will do."
            case .unsupportedLanguageOrLocale:
                question = "Tell me in English, please."
            default:
                throw error
            }
            return Answer(decision: .ask, minutes: 0, reply: question)
        }
    }
}
