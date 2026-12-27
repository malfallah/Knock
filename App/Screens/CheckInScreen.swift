import CoachCore
import SwiftUI

/// The talk with the gatekeeper. Its last words are large, the rest is small above.
struct CheckInScreen: View {
    @State private var app: GatedApp
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    private let door = Door.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var talk: Conversation
    @State private var text = ""
    @State private var pending: String?
    @State private var decidedAt: Date?
    /// Set while the pass without the gatekeeper is waiting.
    @State private var waitEnd: Date?
    @FocusState private var isTyping: Bool

    init(app: GatedApp, go: @escaping (RootScreen.Place) -> Void) {
        _app = State(initialValue: app)
        _talk = State(initialValue: Conversation(app: app))
        self.go = go
    }

    var body: some View {
        Page {
            Button("Close") { go(.home) }
            Spacer()
            appMenu
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                Spacer(minLength: 0)
                ForEach(small) { line in
                    Text(line.text)
                        .foregroundStyle(Color.muted)
                        .multilineTextAlignment(line.isMine ? .trailing : .leading)
                        .frame(maxWidth: .infinity, alignment: line.isMine ? .trailing : .leading)
                        .padding(line.isMine ? .leading : .trailing, 48)
                        .accessibilityLabel(line.isMine ? "You: \(line.text)" : line.text)
                }
                large
                    .id(talk.turns.count * 2 + (pending == nil ? 0 : 1))
                    .transition(.offset(y: 14).combined(with: .opacity))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
        } bottom: {
            bottom
        }
        .buttonStyle(LinkButton())
        .defaultScrollAnchor(.bottom)
        .onAppear {
            Gatekeeper.warmUp()
            isTyping = true
        }
        .onChange(of: store.state.gateCount) {
            // Stopped at the gate again: an old answer or an empty screen for
            // another app makes way for the door.
            if talk.isDecided || (talk.turns.isEmpty && pending == nil) { go(.home) }
        }
        .sensoryFeedback(trigger: talk.turns.count) { _, _ in
            switch talk.outcome {
            case .allow: .success
            case .deny: .warning
            default: .impact(weight: .light)
            }
        }
    }

    // MARK: Parts

    @ViewBuilder
    private var appMenu: some View {
        if talk.turns.isEmpty, pending == nil, waitEnd == nil {
            Menu {
                ForEach(store.state.apps) { other in
                    Button(other.name) {
                        app = other
                        talk = Conversation(app: other)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(app.name)
                    Image(systemName: "chevron.up.chevron.down").imageScale(.small)
                }
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 10)
                .frame(minHeight: 44)
            }
            .accessibilityLabel("App: \(app.name)")
        } else {
            Text(app.name).padding(.horizontal, 10)
        }
    }

    private struct Line: Identifiable {
        let id: Int
        let text: String
        let isMine: Bool
    }

    /// Everything but the last words of the gatekeeper.
    private var small: [Line] {
        var lines: [(String, Bool)] = []
        for (i, turn) in talk.turns.enumerated() {
            lines.append((turn.reason, true))
            if case .ask(let question) = turn.outcome, i < talk.turns.count - 1 || pending != nil {
                lines.append((question, false))
            }
        }
        if let pending { lines.append((pending, true)) }
        return lines.enumerated().map { Line(id: $0, text: $1.0, isMine: $1.1) }
    }

    @ViewBuilder
    private var large: some View {
        if let waitEnd {
            TimelineView(.periodic(from: .now, by: 1)) { time in
                let left = max(0, Int(waitEnd.timeIntervalSince(time.date).rounded(.up)))
                heading("The gatekeeper can't answer now.", "Wait here with the thought for \(count(left, "second")).")
            }
        } else if pending != nil {
            heading("Thinking…", nil)
        } else {
            switch talk.outcome {
            case nil: heading("What are you going in for?", nil)
            case .ask(let question): heading(question, nil)
            case .deny(let reply): heading("Not now.", reply)
            case .allow(let minutes, let reply): heading("Fair. \(count(minutes, "minute")).", reply)
            }
        }
    }

    private func heading(_ title: String, _ detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(title.count > 90 ? .number(24) : .heading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("gatekeeper")
            if let detail { Text(detail).font(.lead).accessibilityIdentifier("reply") }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, small.isEmpty ? 0 : 14)
    }

    @ViewBuilder
    private var bottom: some View {
        switch talk.outcome {
        case .allow(let minutes, _):
            Button("Open the door") {
                go(.home)
                if let decidedAt, Clock.now.date.timeIntervalSince(decidedAt) > 300 {
                    door.problem = "That answer is a while ago. Check in again."
                } else {
                    Task { await door.open(app, minutes: minutes) }
                }
            }
            .buttonStyle(BigButton())
        case .deny:
            EmergencyButton { go(.home) }
            Button("See your tree") { go(.tree) }.buttonStyle(BigButton())
        case nil, .ask:
            if waitEnd == nil { field }
        }
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("In your own words").foregroundStyle(Color.muted).accessibilityHidden(true)
            HStack(spacing: 8) {
                TextField("", text: $text)
                    .focused($isTyping)
                    .submitLabel(.send)
                    .onSubmit(send)
                    .onChange(of: text) { if text.count > 140 { text = String(text.prefix(140)) } }
                    .padding(.horizontal, 22)
                    .frame(minHeight: 58)
                    .background(Color.field, in: .rect(cornerRadius: 29))
                    .accessibilityLabel("In your own words")
                Button("Ask", action: send)
                    .font(.label)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 58)
                    .foregroundStyle(Color.sand)
                    .background(Color.ink, in: .rect(cornerRadius: 29))
                    .buttonStyle(.plain)
                    .opacity(canSend ? 1 : 0.4)
                    .disabled(!canSend)
            }
        }
    }

    // MARK: Talk

    private var canSend: Bool {
        pending == nil && !Conversation.clean(text).isEmpty
    }

    private func send() {
        guard canSend else { return }
        let reason = Conversation.clean(text)
        text = ""
        move { pending = reason }
        Task {
            await judge(reason)
            if case .ask = talk.outcome { isTyping = true }
        }
    }

    private func judge(_ reason: String) async {
        let now = Clock.now
        guard case .open(let most) = store.state.gate(at: now) else { return go(.home) }
        do {
            let answer = try await Gatekeeper.judge(reason, in: talk, state: store.state, maxMinutes: most, now: now)
            move {
                talk.add(reason, answer: answer, state: store.state, maxMinutes: most)
                pending = nil
            }
        } catch {
            store.note("The gatekeeper could not answer: \(error)")
            await waitInstead(reason, most: most)
        }
        if talk.isDecided { decidedAt = Clock.now.date }
        if let record = talk.record(now: Clock.now.date) { store.change { $0.remember(record, now: Clock.now) } }
    }

    /// The gatekeeper cannot answer, so a minute of waiting takes its place.
    private func waitInstead(_ reason: String, most: Int) async {
        let end = Date.now.addingTimeInterval(60)
        isTyping = false
        move { waitEnd = end }
        while end > .now {
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
        }
        move {
            talk.allowWithoutModel(reason, maxMinutes: most)
            waitEnd = nil
            pending = nil
        }
    }

    private func move(_ change: () -> Void) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.6), change)
    }
}
