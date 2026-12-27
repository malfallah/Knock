import AppIntents
import CoachCore
import Foundation

/// The second action of the "is opened" automation. Waits until the pass ends.
///
/// On its own, the app then comes to the front if the person is still in the
/// gated app. With Foqos the next action locks, so this always waits for the
/// end of the pass, also when the app was closed in between.
struct GuardIntent: LongRunningIntent {
    static let title: LocalizedStringResource = "Guard Until the Pass Ends"
    static let description = IntentDescription("Run this after Check the Gate. Acts when the pass ends.")
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @Parameter(title: "App", description: "The name of the app, or Shortcut Input")
    var app: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Guard \(\.$app) until the pass ends")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = CoachStore.shared
        // No visit means the gate was closed, so there is nothing to guard.
        guard let visit = store.state.openVisit(app) else { return .result() }
        store.note("Guard started")
        do {
            try await wait(for: visit)
            if Variant.usesFoqos {
                store.note("Guard: time is up, Foqos locks now")
            } else if store.state.openVisit(app) == visit, visit.passEnd <= .now {
                store.note("Guard: time is up and the app is still open")
                try await continueInForeground("Your time is up", alwaysConfirm: false)
                store.note("Guard brought our app to the front")
            } else {
                store.note("Guard not needed, the app was closed")
            }
        } catch {
            store.note("Guard stopped early: \(error)")
            throw error
        }
        return .result()
    }

    @MainActor
    private func wait(for visit: CoachState.Visit) async throws {
        let total = max(1, visit.passEnd.timeIntervalSinceNow)
        progress.totalUnitCount = Int64(total.rounded(.up))
        try await performBackgroundTask { @MainActor @Sendable in
            while isNeeded(visit) {
                // Without progress, iOS ends the wait early.
                progress.completedUnitCount = Int64(total - visit.passEnd.timeIntervalSinceNow)
                try await Task.sleep(for: .seconds(1))
            }
        }
    }

    @MainActor
    private func isNeeded(_ visit: CoachState.Visit) -> Bool {
        let state = CoachStore.shared.state
        guard Variant.usesFoqos else { return visit.passEnd > .now && state.openVisit(app) == visit }
        // Finishing early moves the end of the pass.
        guard let pass = state.pass, pass.id == visit.passID else { return false }
        return pass.isRunning(at: .now)
    }
}
