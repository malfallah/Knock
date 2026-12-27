import CoachCore
import FoundationModels

/// The fixed shape of every answer.
@Generable
struct Verdict: Equatable {
    @Generable
    enum Decision: Equatable { case ask, deny, allow }

    @Guide(description: "True if the new reason is about the same thing as an earlier reason today, even in other words")
    var repeated: Bool
    var decision: Decision
    @Guide(description: "Minutes allowed. 0 unless the decision is allow", .range(0...10))
    var minutes: Int
    @Guide(description: "At most two short sentences said to the person")
    var reply: String
}

/// Asks the on-device model. Nothing leaves the phone.
enum Gatekeeper {
    private static let instructions = """
        You are a strict gatekeeper for distracting apps on a phone. A person \
        tells you why they want to open an app. Allow only a clear, specific \
        purpose, for as few minutes as it needs. Say no to boredom and habit. \
        Ask one question if the reason is vague.

        You get a list of what was already asked today. Compare the new reason \
        with each entry. It is a repeat if it has the same purpose, about the \
        same person or thing, even in different words. It is not a repeat only \
        because it is the same app or the same kind of activity. Challenge a \
        repeat calmly. Never call the person a liar.
        """

    /// Why the model cannot be used right now, or nil if it is ready.
    static var problem: String? {
        switch SystemLanguageModel.default.availability {
        case .available: nil
        case .unavailable(.appleIntelligenceNotEnabled): "Turn on Apple Intelligence in Settings"
        case .unavailable(.deviceNotEligible): "This iPhone does not support Apple Intelligence"
        case .unavailable(.modelNotReady): "The model is still downloading. Try again later"
        case .unavailable(let other): "Not available: \(other)"
        }
    }

    static func judge(reason: String, app: GatedApp, earlier: [String]) async throws -> Verdict {
        let session = LanguageModelSession(instructions: instructions)
        let prompt = """
            Already asked today:
            \(earlier.map { "- \($0)" }.joined(separator: "\n"))

            New request for \(app.rawValue). Reason: \(reason)
            """
        return try await session.respond(
            to: prompt,
            generating: Verdict.self,
            options: GenerationOptions(samplingMode: .greedy)
        ).content
    }
}
