import CoachCore
import SwiftUI

/// The only screen of the step 0 test app.
struct ProbeScreen: View {
    private let store = ProbeStore.shared
    @State private var ai = AITest()
    @State private var chosenID: GatedApp.ID?
    @State private var isChoosing = false
    @State private var minutes = 2
    @State private var ownReason = ""
    @State private var isStarting = false
    @State private var notice: Notice?
    @FocusState private var isTyping: Bool

    private struct Notice {
        let title: String
        let text: String
    }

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
            if let app = store.state.waitingApp { chosenID = app.id }
        }
        .task { await EndSignal.askPermission() }
        .sheet(isPresented: $isChoosing) { AppPicker() }
        .alert(notice?.title ?? "", isPresented: hasNotice, presenting: notice) { _ in
            Button("OK") {}
        } message: {
            Text($0.text)
        }
    }

    private var hasNotice: Binding<Bool> {
        Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })
    }

    /// The app the pass is for. The first one if the choice was removed.
    private var chosenApp: GatedApp? {
        store.state.apps.first { $0.id == chosenID } ?? store.state.apps.first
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
        if let app = store.state.waitingApp { return "\(app.name) is waiting" }
        return "The gate is closed"
    }

    private func runningPass(now: Date) -> Pass? {
        store.state.pass.flatMap { $0.isRunning(at: now) ? $0 : nil }
    }

    // MARK: Pass

    private func passCard(now: Date) -> some View {
        Card(title: "Test pass") {
            HStack {
                if let chosenApp {
                    Picker("App", selection: Binding(get: { chosenApp.id }, set: { chosenID = $0 })) {
                        ForEach(store.state.apps) { Text($0.name).tag($0.id) }
                    }
                    .labelsHidden()
                } else {
                    Text("No apps yet").foregroundStyle(Color.muted)
                }
                Spacer()
                Button("Choose apps") { isChoosing = true }
                    .buttonStyle(QuietButton())
            }
            Stepper("\(minutes) min", value: $minutes, in: 1...10)
            if runningPass(now: now) == nil {
                Button("Start pass and open \(chosenApp?.name ?? "app")") {
                    guard let app = chosenApp else { return }
                    Task { await startPass(app) }
                }
                .buttonStyle(MainButton())
                .disabled(isStarting || chosenApp == nil)
            } else {
                Button("Open \(chosenApp?.name ?? "app")") {
                    guard let app = chosenApp else { return }
                    Task { await open(app) }
                }
                .buttonStyle(MainButton())
                .disabled(chosenApp == nil)
                Button("End pass now") { store.endPass() }
                    .buttonStyle(QuietButton())
            }
        }
    }

    private func startPass(_ app: GatedApp) async {
        isStarting = true
        defer { isStarting = false }
        // The pass must be saved before the app opens, or the gate stops it again.
        store.startPass(minutes: minutes)
        if await !open(app) { store.endPass() }
    }

    /// Returns false if the app should have opened but did not.
    @discardableResult
    private func open(_ app: GatedApp) async -> Bool {
        guard let url = app.url else {
            notice = Notice(title: "The pass is running", text: "Now open \(app.name) yourself.")
            return true
        }
        let opened = await UIApplication.shared.open(url)
        if !opened {
            notice = Notice(
                title: "Something went wrong", text: "\(app.name) could not be opened. Is it installed?"
            )
            store.note("\(app.name) could not be opened")
        }
        return opened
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
