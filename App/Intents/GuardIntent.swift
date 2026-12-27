import AppIntents
import CoachCore
import Foundation

/// The second action of the "is opened" automation. Waits until the pass ends
/// and brings our app to the front if the person is still in the gated app.
struct GuardIntent: LongRunningIntent {
    static let title: LocalizedStringResource = "Guard Until the Pass Ends"
    static let description = IntentDescription(
        "Run this after Check the Gate. Opens Time Coach when the pass ends and the app is still open."
    )
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @Parameter(title: "App", description: "The name of the app, or Shortcut Input")
    var app: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Guard \(\.$app) until the pass ends")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = ProbeStore.shared
        // No visit means the gate was closed, so there is nothing to guard.
        guard let visit = store.state.openVisit(app) else { return .result() }
        store.note("Guard started")
        do {
            try await wait(for: visit)
            guard store.state.openVisit(app) == visit else {
                store.note("Guard not needed, the app was closed")
                return .result()
            }
            store.note("Guard: time is up and the app is still open")
            try await continueInForeground("Your time is up", alwaysConfirm: false)
            store.note("Guard brought our app to the front")
        } catch {
            store.note("Guard stopped early: \(error)")
            throw error
        }
        return .result()
    }

    /// Returns at the end of the pass, or as soon as the app is closed.
    @MainActor
    private func wait(for visit: ProbeState.Visit) async throws {
        let store = ProbeStore.shared
        let total = max(1, visit.passEnd.timeIntervalSinceNow)
        progress.totalUnitCount = Int64(total.rounded(.up))
        try await performBackgroundTask { @MainActor @Sendable in
            while visit.passEnd > .now, store.state.openVisit(app) == visit {
                // Without progress, iOS ends the wait early.
                progress.completedUnitCount = Int64(total - visit.passEnd.timeIntervalSinceNow)
                try await Task.sleep(for: .seconds(1))
            }
        }
    }
}
