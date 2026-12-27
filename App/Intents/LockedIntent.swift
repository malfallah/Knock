#if FOQOS
import AppIntents
import CoachCore

/// The last action of the "is opened" automation, after "End Foqos Break". It
/// only runs if Foqos did lock, because Shortcuts stops at an error.
struct LockedIntent: AppIntent {
    static let title: LocalizedStringResource = "Confirm the Lock"
    static let description = IntentDescription("Run this after End Foqos Break. Takes back the alarm.")
    static let supportedModes: IntentModes = .background

    @MainActor
    func perform() async throws -> some IntentResult {
        CoachStore.shared.change { $0.lockedAtEnd(now: Clock.now.date) }
        await EndSignal.shared.finish()
        return .result()
    }
}
#endif
