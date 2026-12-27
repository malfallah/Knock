import AppIntents

/// The second way to build the gate, in case `GateIntent` cannot reliably open
/// our app: this only answers, and the "Open App" action in Shortcuts opens it.
struct GateStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "Is the Gate Closed"
    static let description = IntentDescription(
        "Answers yes if no free time is left and no pass is running. Use it with If and Open App."
    )
    static let supportedModes: IntentModes = .background

    @Parameter(title: "App", description: "The name of the app, or Shortcut Input")
    var app: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Is the gate closed for \(\.$app)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        .result(value: CoachStore.shared.change { $0.appOpened(app, via: "backup", now: Clock.now) })
    }
}
