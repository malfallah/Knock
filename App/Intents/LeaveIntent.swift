import AppIntents

/// Runs when a gated app is closed. Records whether it was closed in time.
struct LeaveIntent: AppIntent {
    static let title: LocalizedStringResource = "Record Leaving"
    static let description = IntentDescription("Run this when a gated app is closed.")
    static let supportedModes: IntentModes = .background

    @Parameter(title: "App", description: "The name of the app, or Shortcut Input")
    var app: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Record leaving \(\.$app)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        CoachStore.shared.change { _ = $0.appClosed(app, now: Clock.now) }
        await EndSignal.shared.finish()
        return .result()
    }
}
