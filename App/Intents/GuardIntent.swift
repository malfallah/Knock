import AppIntents
import CoachCore
import Foundation
import UIKit

/// The second action of the "is opened" automation. Waits until the free time
/// or the pass ends. If the person is still in the app then, ours comes to the front.
struct GuardIntent: LongRunningIntent {
    static let title: LocalizedStringResource = "Guard Until the Pass Ends"
    static let description = IntentDescription("Run this after Check the Gate. Opens Knock when your time ends.")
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
        guard let visit = store.state.openVisit(app) else {
            finish()
            return .result()
        }
        store.note("Guard started")
        do {
            let result = Result()
            try await performBackgroundTask { @MainActor @Sendable in
                result.isLate = try await wait(for: visit)
                finish()
            }
            if result.isLate {
                store.note("Guard: time is up and the app is still open")
                try await continueInForeground("Your time is up", alwaysConfirm: false)
                store.note("Guard brought our app to the front")
            } else {
                store.note("Guard not needed, the app was closed")
            }
        } catch {
            // Without the guard nobody notices when the phone is unlocked.
            let isPhoneLocked = !UIApplication.shared.isProtectedDataAvailable
            store.change { $0.guardStopped(app, isPhoneLocked: isPhoneLocked, now: Clock.now) }
            store.note("Guard stopped early: \(error)")
            throw error
        }
        return .result()
    }

    /// Fills the counter. Left unfinished, iPhone can go on counting after the
    /// app was closed, and call it a timeout in the end.
    @MainActor
    private func finish() {
        progress.totalUnitCount = max(1, progress.totalUnitCount)
        progress.completedUnitCount = progress.totalUnitCount
        // Locking the phone could put our app to sleep before iPhone hears that
        // the guard is done.
        let stay = Stay()
        stay.id = UIApplication.shared.beginBackgroundTask { stay.end() }
        Task {
            try? await Task.sleep(for: .seconds(5))
            stay.end()
        }
    }

    /// Keeps our app awake for a moment.
    @MainActor
    private final class Stay {
        var id = UIBackgroundTaskIdentifier.invalid

        func end() {
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
    }

    /// Carries the answer out of the background task.
    @MainActor
    private final class Result { var isLate = false }

    /// True if the time ran out with the app still open.
    @MainActor
    private func wait(for first: CoachState.Visit) async throws -> Bool {
        let store = CoachStore.shared
        var visit = first
        var seconds: Int64 = 0
        while true {
            let isLocked = !UIApplication.shared.isProtectedDataAvailable
            if store.state.isLocked(app) {
                if !isLocked {
                    store.change { $0.phoneUnlocked(app, now: Clock.now) }
                    guard let next = store.state.openVisit(app) else { return false }
                    visit = next
                }
            } else {
                // Shorter free time moves the end of the same visit.
                guard let current = store.state.openVisit(app), current.isSame(as: visit) else { return false }
                if current.end <= .now { return true }
                if isLocked { store.change { $0.phoneLocked(app, now: Clock.now.date) } }
            }
            // Without progress, iOS ends the wait early.
            seconds += 1
            progress.totalUnitCount = seconds + Int64(max(1, visit.end.timeIntervalSinceNow))
            progress.completedUnitCount = seconds
            try await Task.sleep(for: .seconds(1))
        }
    }
}
