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
    @State private var isReading = false
    @State private var judging: Task<Void, Never>?
    @State private var decidedAt: Date?
    /// Set while the pass without the gatekeeper is waiting.
    @State private var waitEnd: Date?
    /// The minutes of the pass while the key turns.
    @State private var opening: Int?
    @FocusState private var isTyping: Bool

    init(app: GatedApp, go: @escaping (RootScreen.Place) -> Void) {
        _app = State(initialValue: app)
        _talk = State(initialValue: Conversation(app: app))
        self.go = go
    }

    var body: some View {
        if let opening {
            Opening(growth: store.state.tree?.growth ?? 0) {
                door.open(app, minutes: opening)
                go(.home)
            }
            .transition(.opacity)
        } else {
            chat
        }
    }

    private var chat: some View {
        Page {
            Button("Close") { go(.home) }.frame(maxWidth: .infinity, alignment: .leading)
            // Above the keyboard there is little room, and the face must stay in view.
            if isTyping { knox.frame(width: 70, height: 82) }
            appMenu.lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: .trailing)
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                if !isTyping { knox.frame(height: 176).frame(maxWidth: .infinity).padding(.bottom, 6) }
                ForEach(small) { line in bubble(line) }
                if let finding { evidence(finding).transition(.offset(y: 14).combined(with: .opacity)) }
                large
                    .id(talk.turns.count * 2 + (pending == nil ? 0 : 1))
                    .transition(.offset(y: 14).combined(with: .opacity))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
            .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: isTyping)
        } bottom: {
            bottom
        }
        .buttonStyle(LinkButton())
        .defaultScrollAnchor(.bottom)
        .onAppear {
            Gatekeeper.warmUp()
            isTyping = true
        }
        // Leaving takes the question back.
        .onDisappear { judging?.cancel() }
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

    private var knox: some View {
        Knox(mood: mood, badge: finding.map { $0.kind == .untrue ? .wrong : .unsure })
    }

    private var name: String { store.state.settings.userName }

    /// "Not now, Sam."
    private func toYou(_ words: String, _ end: String) -> String {
        name.isEmpty ? words + end : "\(words), \(name)\(end)"
    }

    /// What was wrong with the last reason. Shown only then.
    private var finding: Finding? { pending == nil ? talk.turns.last?.finding : nil }

    private var mood: Knox.Mood {
        if pending != nil { return isReading ? .reading : .thinking }
        if finding != nil { return .doubt }
        return switch talk.outcome {
        case .allow: .yes
        case .deny: .no
        default: .listening
        }
    }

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
        var isRead = false
    }

    /// Everything but the last words of the gatekeeper.
    private var small: [Line] {
        var lines: [Line] = []
        for (i, turn) in talk.turns.enumerated() {
            lines.append(Line(id: lines.count, text: turn.reason, isMine: true))
            if case .ask(let question) = turn.outcome, i < talk.turns.count - 1 || pending != nil {
                lines.append(Line(id: lines.count, text: question, isMine: false))
            }
        }
        if let pending { lines.append(Line(id: lines.count, text: pending, isMine: true, isRead: true)) }
        return lines
    }

    @ViewBuilder
    private func bubble(_ line: Line) -> some View {
        if line.isMine {
            Text(line.text)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.soft)
                .overlay { if line.isRead, isReading { Beam() } }
                .clipShape(.rect(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 6, topTrailingRadius: 20))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 40)
                .accessibilityLabel("You: \(line.text)")
        } else {
            Text(line.text)
                .foregroundStyle(Color.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 40)
        }
    }

    private func evidence(_ finding: Finding) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 10) { cards(finding) }
            VStack(spacing: 10) { cards(finding) }
        }
        .padding(.top, 6)
    }

    @ViewBuilder
    private func cards(_ finding: Finding) -> some View {
        if finding.kind == .untrue { card("You said", finding.said) }
        card(finding.kind == .untrue ? "I saw" : "Why I doubt it", finding.because)
    }

    private func card(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.small).foregroundStyle(Color.muted)
            Text(text).font(.label)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.field, in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var large: some View {
        if let waitEnd {
            TimelineView(.periodic(from: .now, by: 1)) { time in
                let left = max(0, Int(waitEnd.timeIntervalSince(time.date).rounded(.up)))
                heading("I can't think right now.", "Wait here with the thought for \(count(left, "second")).")
            }
        } else if pending != nil {
            heading("Hmm…", nil)
        } else if let finding, case .ask(let question)? = talk.outcome {
            heading(toYou(finding.kind == .untrue ? "That's not true" : "That sounds like a lie", "."), question)
        } else {
            switch talk.outcome {
            case nil: heading(toYou("What for", "?"), nil)
            case .ask(let question): heading(question, nil)
            case .deny(let reply): heading(toYou("Not now", "."), reply)
            case .allow(let minutes, let reply): heading("\(toYou("Go on", ".")) \(count(minutes, "minute")).", reply)
            }
        }
    }

    private func heading(_ title: String, _ detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Typed(text: title)
                .font(title.count > 70 ? .number(23) : .number(29))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("gatekeeper")
            if let detail {
                Text(detail).font(.lead).foregroundStyle(Color.muted).accessibilityIdentifier("reply")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var bottom: some View {
        switch talk.outcome {
        case .allow(let minutes, _):
            Button("Open the door") {
                if let decidedAt, Clock.now.date.timeIntervalSince(decidedAt) > 300 {
                    go(.home)
                    door.problem = "That answer is a while ago. Knock again."
                } else {
                    move { opening = minutes }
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
        HStack(spacing: 8) {
            TextField("", text: $text, prompt: Text("In your own words").foregroundStyle(Color.muted))
                .focused($isTyping)
                .submitLabel(.send)
                .onSubmit(send)
                .onChange(of: text) { if text.count > 140 { text = String(text.prefix(140)) } }
                .padding(.leading, 22)
                .frame(minHeight: 58)
                .accessibilityLabel("In your own words")
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(Color.forest, in: .circle)
            }
            .buttonStyle(.plain)
            .opacity(canSend ? 1 : 0.35)
            .disabled(!canSend)
            .accessibilityLabel("Send")
            .accessibilityIdentifier("send-reason")
            .padding(.trailing, 6)
        }
        .background(Color.field, in: .rect(cornerRadius: 29))
    }

    // MARK: Talk

    private var canSend: Bool {
        pending == nil && !Conversation.clean(text).isEmpty
    }

    private func send() {
        guard canSend else { return }
        let reason = Conversation.clean(text)
        text = ""
        move {
            pending = reason
            isReading = true
        }
        judging = Task {
            await judge(reason)
            guard !Task.isCancelled else { return }
            if case .ask = talk.outcome { isTyping = true }
        }
    }

    private func judge(_ reason: String) async {
        let now = Clock.now
        guard case .open(let most) = store.state.gate(at: now) else { return go(.home) }
        // Long enough to see that every word is read.
        async let pause: Void? = try? Task.sleep(for: .seconds(1.3))
        let turning = Task {
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { move { isReading = false } }
        }
        defer { turning.cancel() }
        do {
            let answer = try await Gatekeeper.judge(reason, in: talk, state: store.state, maxMinutes: most, now: now)
            _ = await pause
            guard !Task.isCancelled else { return }
            move {
                talk.add(reason, answer: answer, state: store.state, maxMinutes: most, now: now.date)
                pending = nil
            }
        } catch {
            guard !Task.isCancelled else { return }
            store.note("The gatekeeper could not answer: \(error)")
            await waitInstead(reason, most: most)
            guard !Task.isCancelled else { return }
        }
        if finding != nil {
            Sounds.play(.doubt)
        } else {
            switch talk.outcome {
            case .allow: Sounds.play(.yes)
            case .deny: Sounds.play(.no)
            default: break
            }
        }
        if talk.isDecided {
            decidedAt = Clock.now.date
            isTyping = false
        }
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
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.5), change)
    }
}

/// Words that appear one after another. The space for all of them is
/// there from the start, and VoiceOver reads them at once.
struct Typed: View {
    let text: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

    var body: some View {
        Text(styled)
            .accessibilityLabel(text)
            .task(id: text) {
                shown = 0
                while !reduceMotion, let space = text.dropFirst(shown + 1).firstIndex(of: " ") {
                    withAnimation(.easeOut(duration: 0.15)) { shown = text.distance(from: text.startIndex, to: space) }
                    do { try await Task.sleep(for: .milliseconds(90)) } catch { return }
                }
                shown = text.count
            }
    }

    private var styled: AttributedString {
        var hidden = AttributedString(String(text.dropFirst(shown)))
        hidden.foregroundColor = .clear
        return AttributedString(String(text.prefix(shown))) + hidden
    }
}

/// Light that runs over a sentence while it is read.
private struct Beam: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRight = false

    var body: some View {
        if !reduceMotion {
            GeometryReader { space in
                LinearGradient(colors: [.sun.opacity(0), .sun.opacity(0.85), .sun.opacity(0)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 54)
                    .offset(x: isRight ? space.size.width : -54)
            }
            .onAppear { withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { isRight = true } }
            .allowsHitTesting(false)
        }
    }
}
