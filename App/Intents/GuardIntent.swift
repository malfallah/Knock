import AppIntents

/// Earlier versions waited here for the end of the time, which put a counter on
/// the screen. Now a notification does it, see `TimeIntent`. This stays, so
/// automations that still have it do not break.
struct GuardIntent: AppIntent {
    static let title: LocalizedStringResource = "Guard Until the Pass Ends"
    static let description = IntentDescription("Not needed any more. You can remove it.")
    static let isDiscoverable = false
    static let supportedModes: IntentModes = .background

    @Parameter(title: "App", description: "The name of the app, or Shortcut Input")
    var app: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Guard \(\.$app) until the pass ends")
    }

    func perform() async throws -> some IntentResult { .result() }
}
