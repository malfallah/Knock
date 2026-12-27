import AppIntents
import UIKit

/// Runs when a gated app is opened. Brings our app to the front by itself.
struct GateIntent: AppIntent {
    static let title: LocalizedStringResource = "Check the Gate"
    static let description = IntentDescription(
        "Run this when a gated app is opened. Opens Time Coach unless a pass is running."
    )
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @Parameter(title: "App", description: "Instagram, TikTok or YouTube")
    var app: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Check the gate for \(\.$app)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = ProbeStore.shared
        guard store.appOpened(app, via: "direct") else { return .result() }
        if UIApplication.shared.applicationState == .active {
            store.cameToFront()
            return .result()
        }
        do {
            try await continueInForeground(alwaysConfirm: false)
        } catch {
            store.note("iPhone refused to bring our app to the front: \(error)")
            throw error
        }
        return .result()
    }
}
