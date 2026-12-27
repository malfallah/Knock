import CoachCore
import SwiftUI

/// The only screen of the step 0 test app.
struct ProbeScreen: View {
    private let store = ProbeStore.shared
    @State private var ai = AITest()
    @State private var chosenApp = GatedApp.instagram
    @State private var minutes = 2
    @State private var ownReason = ""
    @State private var isStarting = false
    @State private var problem: String?
    @FocusState private var isTyping: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TimelineView(.periodic(from: .now, by: 1)) { time in
                    VStack(spacing: 16) {
                        header(now: time.date)
                        passCard(now: time.date)
                    }
                }
                countCard
                aiCard
                logCard
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.sand)
        .foregroundStyle(Color.ink)
        .tint(Color.forest)
        .onChange(of: store.state.gateCount, initial: true) {
            if let app = store.state.waitingApp { chosenApp = app }
        }
        .task { await PassEndNotice.askPermission() }
        .alert("Something went wrong", isPresented: hasProblem) {
            Button("OK") {}
        } message: {
            Text(problem ?? "")
        }
    }

    private var hasProblem: Binding<Bool> {
        Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })
    }

    // MARK: Status

    private func header(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title(now: now))
                .font(.largeTitle.weight(.semibold))
                .contentTransition(.opacity)
                .accessibilityIdentifier("status")
            Text("Test app. Data kept since \(store.state.createdAt.formatted(date: .abbreviated, time: .shortened)).")
                .font(.subheadline)
                .foregroundStyle(Color.muted)
            if let problem = store.storageProblem {
                Text(problem).font(.subheadline).foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
    }

    private func title(now: Date) -> String {
        if let pass = runningPass(now: now) {
            let left = Int(pass.end.timeIntervalSince(now).rounded(.up))
            return "Pass running, \(Duration.seconds(left).formatted(.time(pattern: .minuteSecond))) left"
        }
        if let app = store.state.waitingApp { return "\(app.rawValue) is waiting" }
        return "The gate is closed"
    }

    private func runningPass(now: Date) -> Pass? {
        store.state.pass.flatMap { $0.isRunning(at: now) ? $0 : nil }
    }

    // MARK: Pass

    private func passCard(now: Date) -> some View {
        Card(title: "Test pass") {
            Picker("App", selection: $chosenApp) {
                ForEach(GatedApp.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            Stepper("\(minutes) min", value: $minutes, in: 1...10)
            if runningPass(now: now) == nil {
                Button("Start pass and open \(chosenApp.rawValue)") {
                    Task { await startPass() }
                }
                .buttonStyle(MainButton())
                .disabled(isStarting)
            } else {
                Button("Open \(chosenApp.rawValue)") {
                    Task { await open(chosenApp) }
                }
                .buttonStyle(MainButton())
                Button("End pass now", action: endPass)
                    .buttonStyle(QuietButton())
            }
        }
    }

    private func startPass() async {
        isStarting = true
        defer { isStarting = false }
        let app = chosenApp
        // The pass must be saved before the app opens, or the gate stops it again.
        store.startPass(minutes: minutes)
        scheduleNotice()
        if await !open(app) { endPass() }
    }

    /// Runs on its own, so a problem with notifications never holds up a pass.
    private func scheduleNotice() {
        guard let pass = store.state.pass else { return }
        Task {
            if let problem = await PassEndNotice.schedule(at: pass.end) { store.note(problem) }
            // The pass may have been ended in the meantime.
            if store.state.pass != pass { PassEndNotice.cancel() }
        }
    }

    @discardableResult
    private func open(_ app: GatedApp) async -> Bool {
        let opened = await UIApplication.shared.open(app.url)
        if !opened {
            problem = "\(app.rawValue) could not be opened. Is it installed?"
            store.note("\(app.rawValue) could not be opened")
        }
        return opened
    }

    private func endPass() {
        store.endPass()
        PassEndNotice.cancel()
    }

    // MARK: Counts

    private var countCard: some View {
        Card(title: "Gate count") {
            LabeledContent("Gate closed", value: "\(store.state.gateCount)")
            LabeledContent("Came to the front", value: "\(store.state.frontCount)")
            Text("Open a gated app 20 times without a pass. Both numbers should say 20. If iPhone asks you anything on the way, that try failed.")
                .font(.footnote)
                .foregroundStyle(Color.muted)
            Button("Set back to 0") { store.resetCounts() }
                .buttonStyle(QuietButton())
        }
    }

    // MARK: AI

    private var aiCard: some View {
        Card(title: "Offline AI") {
            Text("Turn on airplane mode and turn off Wi-Fi, then run the test.")
                .font(.footnote)
                .foregroundStyle(Color.muted)
            Button("Test 6 reasons") {
                isTyping = false
                Task { await ai.runSamples() }
            }
            .buttonStyle(MainButton())
            .disabled(ai.isRunning)
            DisclosureGroup("Already asked today (sample)") {
                ForEach(RepeatCheck.earlier, id: \.self) { line in
                    Text(line)
                        .font(.footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 2)
                }
            }
            TextField("Or type your own reason", text: $ownReason, axis: .vertical)
                .focused($isTyping)
                .padding(12)
                .background(Color.sand, in: .rect(cornerRadius: 16))
            Button("Ask the gatekeeper") {
                isTyping = false
                Task { await ai.run(ownReason: ownReason) }
            }
            .buttonStyle(QuietButton())
            .disabled(ai.isRunning || ownReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if ai.isRunning { ProgressView() }
            if let summary = ai.summary {
                Text(summary).font(.headline).accessibilityIdentifier("ai-summary")
            }
            ForEach(ai.rows) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.reason).font(.subheadline.weight(.semibold))
                    Text(mark(row) + row.answer).font(.footnote).foregroundStyle(Color.muted)
                }
            }
        }
    }

    private func mark(_ row: AITest.Row) -> String {
        switch row.isRight {
        case true?: "Right. "
        case false?: "Wrong. "
        case nil: ""
        }
    }

    // MARK: Log

    private var logCard: some View {
        Card(title: "What happened") {
            ShareLink("Share the list", item: logText)
                .buttonStyle(QuietButton())
            ForEach(store.state.log.prefix(40)) { entry in
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.date.formatted(date: .abbreviated, time: .standard))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Color.muted)
                    Text(entry.text).font(.footnote)
                }
            }
        }
    }

    private var logText: String {
        let version = ProcessInfo.processInfo.operatingSystemVersionString
        let counts = "Gate closed \(store.state.gateCount), came to the front \(store.state.frontCount)"
        let lines = store.state.log.map {
            "\($0.date.formatted(date: .numeric, time: .standard))  \($0.text)"
        }
        return (["iOS \(version)", counts, ""] + lines).joined(separator: "\n")
    }
}
