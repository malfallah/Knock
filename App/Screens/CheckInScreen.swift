import CoachCore
import SwiftUI

/// The chat with the gatekeeper.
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
    @State private var isChoosing = false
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
            Opening {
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
            VStack(alignment: .leading, spacing: 14) {
                if !isTyping { knox.frame(height: 176).frame(maxWidth: .infinity).padding(.bottom, 6) }
                ForEach(lines) { line in bubble(line) }
                if let finding { evidence(finding).transition(.offset(y: 14).combined(with: .opacity)) }
                last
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
            switch talk.outcome {
            case .allow, .deny: go(.home)
            case nil where pending == nil: go(.home)
            case nil, .ask: break
            }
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
        if talk.turns.isEmpty, pending == nil {
            // Not a menu: the clock redraws this screen every second, and an open
            // menu can lose the tap then.
            Button { isChoosing = true } label: {
                HStack(spacing: 6) {
                    Text(app.name)
                    Image(systemName: "chevron.up.chevron.down").imageScale(.small)
                }
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 10)
                .frame(minHeight: 44)
            }
            .accessibilityLabel("App: \(app.name)")
            .confirmationDialog("Which app?", isPresented: $isChoosing, titleVisibility: .visible) {
                ForEach(store.state.apps) { other in
                    Button(other.name) {
                        app = other
                        talk = Conversation(app: other)
                        isTyping = true
                    }
                }
            }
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
    private var lines: [Line] {
        var lines = talk.turns.isEmpty && pending == nil ? [] : [Line(id: 0, text: greeting, isMine: false)]
        for (i, turn) in talk.turns.enumerated() {
            lines.append(Line(id: lines.count, text: turn.reason, isMine: true))
            if i < talk.turns.count - 1 || pending != nil { lines.append(Line(id: lines.count, text: turn.words, isMine: false)) }
        }
        if let pending { lines.append(Line(id: lines.count, text: pending, isMine: true, isRead: true)) }
        return lines
    }

    private var greeting: String { Briefing.opening(app: app, state: store.state) }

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
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 32)
                .accessibilityLabel("\(store.state.settings.keeperName): \(line.text)")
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

    /// The newest words of the gatekeeper, or that it is about to answer.
    @ViewBuilder
    private var last: some View {
        if pending != nil {
            Dots()
        } else {
            Typed(text: talk.turns.last?.words ?? greeting)
                .accessibilityIdentifier("gatekeeper")
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 32)
        }
    }

    @ViewBuilder
    private var bottom: some View {
        switch talk.outcome {
        case .allow(let minutes, _):
            Button("Open for \(count(minutes, "minute"))") {
                if let decidedAt, Clock.now.date.timeIntervalSince(decidedAt) > 300 {
                    go(.home)
                    door.problem = "That answer is a while ago. Knock again."
                } else {
                    move { opening = minutes }
                }
            }
            .buttonStyle(BigButton())
        case nil, .ask, .deny:
            // A no is not the end: another try may be better. The field is the same
            // one all the time, so the keyboard stays.
            if talk.offersEmergency { EmergencyButton { go(.home) } }
            field
        }
    }

    private var field: some View {
        HStack(spacing: 8) {
            TextField("", text: $text, prompt: Text("Message").foregroundStyle(Color.muted))
                .focused($isTyping)
                .submitLabel(.send)
                .onSubmit(send)
                .onChange(of: text) { if text.count > 280 { text = String(text.prefix(280)) } }
                .padding(.leading, 22)
                .frame(minHeight: 58)
                .accessibilityLabel("Message")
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
        emptyField()
        move {
            pending = reason
            isReading = true
        }
        judging = Task {
            await judge(reason)
            guard !Task.isCancelled else { return }
            if !talk.isDecided { isTyping = true }
        }
    }

    /// The field of iOS can go on showing what was sent, although the text is gone: the
    /// keyboard finishes a word after "send". A second change makes it look again.
    private func emptyField() {
        text = ""
        Task {
            for wait in [60, 400] {
                try? await Task.sleep(for: .milliseconds(wait))
                // They write the next message already.
                guard text.isEmpty else { return }
                text = " "
                try? await Task.sleep(for: .milliseconds(30))
                text = String(text.trimmingPrefix(while: \.isWhitespace))
            }
        }
    }

    private func judge(_ reason: String) async {
        let now = Clock.now
        guard case .open(let most) = store.state.gate(at: now) else { return go(.home) }
        // Long enough to see that every word is read.
        async let pause: Void? = try? Task.sleep(for: .seconds(0.7))
        let turning = Task {
            try? await Task.sleep(for: .seconds(0.9))
            if !Task.isCancelled { move { isReading = false } }
        }
        defer { turning.cancel() }
        let answer = await Gatekeeper.judge(reason, in: talk, state: store.state, maxMinutes: most, now: now)
        var next = talk
        next.add(reason, answer: answer, state: store.state, maxMinutes: most, now: now.date)
        next = await Gatekeeper.speak(in: next, state: store.state, now: now)
        _ = await pause
        guard !Task.isCancelled else { return }
        move {
            talk = next
            pending = nil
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
                    do { try await Task.sleep(for: .milliseconds(45)) } catch { return }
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

/// Three dots, as in every chat, while the other side writes.
private struct Dots: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isUp = false

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(Color.muted)
                    .frame(width: 8, height: 8)
                    .opacity(isUp ? 1 : 0.3)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.5).repeatForever().delay(Double(i) * 0.16), value: isUp)
            }
        }
        .frame(height: 24)
        .onAppear { isUp = true }
        .accessibilityElement()
        .accessibilityLabel("Writing")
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
