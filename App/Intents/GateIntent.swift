import AppIntents

/// Runs when a gated app is opened. Brings our app to the front by itself.
struct GateIntent: AppIntent {
    static let title: LocalizedStringResource = "Check the Gate"
    static let description = IntentDescription(
        "Run this when a gated app is opened. Opens Time Coach unless a pass is running."
    )
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @Parameter(title: "App", description: "The name of the app, or Shortcut Input")
    var app: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Check the gate for \(\.$app)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let store = ProbeStore.shared
        guard store.appOpened(app, via: "direct") else {
            await EndSignal.shared.finish()
            return .result()
        }
        do {
            try await continueInForeground(alwaysConfirm: false)
        } catch {
            store.frontRefused("\(error)")
            throw error
        }
        return .result()
    }
}
