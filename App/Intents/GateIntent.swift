import AppIntents

/// Runs when a gated app is opened. Brings our app to the front by itself.
struct GateIntent: AppIntent {
    static let title: LocalizedStringResource = "Check the Gate"
    static let description = IntentDescription(
        "Run this when a gated app is opened. Opens the coach unless a pass is running."
    )
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @Parameter(title: "App", description: "The name of the app, or Shortcut Input")
    var app: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Check the gate for \(\.$app)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = CoachStore.shared
        guard store.change({ $0.appOpened(app, via: "direct", now: Clock.now) }) else {
            await EndSignal.shared.finish()
            return .result()
        }
        do {
            try await continueInForeground(alwaysConfirm: false)
        } catch {
            store.change { $0.frontRefused("\(error)", now: Clock.now.date) }
            // With Foqos, the next action must still run: it locks the app.
            if !Variant.usesFoqos { throw error }
        }
        return .result()
    }
}
