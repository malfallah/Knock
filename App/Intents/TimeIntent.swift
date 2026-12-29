import AppIntents
import CoachCore
import UIKit

/// Runs with every notification of our app. If one came because the time is up
/// and the person is still in a gated app, ours comes to the front.
struct TimeIntent: AppIntent {
    static let title: LocalizedStringResource = "Check the Time"
    static let description = IntentDescription(
        "Run this when Knock sends a notification. Opens Knock when your time is up and you are still in a gated app."
    )
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = CoachStore.shared
        // iPhone hides the data of apps a few seconds after it is locked.
        let isLocked = !UIApplication.shared.isProtectedDataAvailable
        guard store.change({ $0.timeChecked(isPhoneLocked: isLocked, now: Clock.now) }) else {
            store.note("A notification started the automation, nothing to do")
            await EndSignal.shared.finish()
            return .result()
        }
        do {
            try await continueInForeground(alwaysConfirm: false)
            store.note("Our app came to the front because the time is up")
        } catch {
            store.change { $0.frontRefused("\(error)", now: Clock.now.date) }
            throw error
        }
        return .result()
    }
}
