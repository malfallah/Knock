import CoachCore
import SwiftUI

/// How things stand, and the one thing to do now.
struct HomeScreen: View {
    let gate: Gate
    let now: Moment
    private let goTo: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    private let door = Door.shared
    @State private var sensor = KnockSensor()

    init(gate: Gate, now: Moment, go: @escaping (RootScreen.Place) -> Void) {
        self.gate = gate
        self.now = now
        goTo = go
    }

    /// Whoever goes elsewhere is not knocking any more.
    private func go(_ place: RootScreen.Place) {
        sensor.stop()
        goTo(place)
    }

    var body: some View {
        if case .running(let pass) = gate { inside(pass) } else { outside }
    }

    // MARK: At the door

    private var outside: some View {
        Page(background: isNight ? .night : .sand, ink: isNight ? .sand : .ink) {
            Button { go(.path) } label: {
                HStack(spacing: 6) {
                    Text("Level \(store.state.level)")
                    if store.state.seenLevel < store.state.level { Circle().fill(Color.alert).frame(width: 9, height: 9) }
                }
            }
            .accessibilityLabel("Level \(store.state.level)")
            .accessibilityHint("Shows the path")
            Spacer()
            #if TESTVERSION
            DemoButton(go: go)
            Spacer()
            #endif
            Button("Settings") { go(.settings) }
        } content: {
            VStack(spacing: 0) {
                if let title = store.state.title { TitleBadge(title: title).padding(.top, 6) }
                Spacer(minLength: 8)
                picture.frame(maxHeight: 330)
                if isOpen { KnockDots(count: sensor.count).padding(.top, 14) }
                Spacer(minLength: 20)
                if !store.state.settings.userName.isEmpty {
                    Text("Hi \(store.state.settings.userName)").foregroundStyle(isNight ? .soft : Color.muted).padding(.bottom, 2)
                }
                headline(title, detail, color: isNight ? .soft : .muted)
                if let problem { warning(problem) }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
            .onKnocks(sensor, isOn: isOpen, limit: store.state.settings.neededKnock) { _ in knock() }
        } bottom: {
            buttons
        }
        .buttonStyle(LinkButton(color: isNight ? .sand : .muted))
    }

    @ViewBuilder
    private var picture: some View {
        switch gate {
        case .free(let left):
            Window(sunHeight: left / Double(max(1, store.state.settings.freeMinutes * 60)))
            .accessibilityElement()
            .accessibilityLabel("An open keyhole. Behind it: \(store.state.place.name)")
        case .open: Knox(showsLock: true).modifier(Knocked(count: sensor.count))
        case .bedtime: Knox(mood: .asleep, tint: .nightFrame)
        default: Knox(mood: .asleep)
        }
    }

    private func headline(_ title: String, _ detail: String, color: Color) -> some View {
        Group {
            Text(title)
                .font(.heading)
                .contentTransition(.numericText())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("title")
            Text(detail)
                .foregroundStyle(color)
                .padding(.top, 8)
                .accessibilityIdentifier("detail")
        }
    }

    @ViewBuilder
    private var buttons: some View {
        switch gate {
        case .open:
            Button("Or tap here") {
                Sounds.play(.knock)
                knock()
            }
            .buttonStyle(BigButton(kind: .soft))
            .accessibilityLabel("Knock")
            .accessibilityInputLabels(["Knock", "Or tap here"])
        case .free:
            challenge
        case .bedtime:
            EmergencyButton().buttonStyle(BigButton(kind: .outline))
        default:
            EmergencyButton()
            challenge
        }
    }

    private var challenge: some View {
        let wait = store.state.daysUntilNextWeek
        return Button(store.state.runningWeek.map { "\($0.challenge.name($0.isHard)), \($0.goodDays) of \(Rules.challengeDays)" } ?? (wait > 0 ? "Next challenge in \(count(wait, "day"))" : "Start a challenge")) {
            go(.challenge)
        }
        .buttonStyle(BigButton(kind: .soft))
        .accessibilityIdentifier("challenge")
    }

    private func knock() {
        let state = store.state
        let last = state.pass.flatMap { state.app(of: $0) }
        if let app = state.waitingApp ?? state.apps.first(where: { $0 == last }) ?? state.apps.first {
            go(.checkIn(app))
        } else {
            go(.edit(.apps))
        }
    }

    private var isOpen: Bool {
        if case .open = gate { true } else { false }
    }

    private var isNight: Bool {
        if case .bedtime = gate { true } else { false }
    }

    private var title: String {
        switch gate {
        case .free(let left): hours(Int((left / 60).rounded(.up))) + " left"
        case .open: count(store.state.passesLeft, "pass", "passes") + " left"
        case .waiting(let date), .done(let date), .bedtime(let date), .held(let date): "Closed until \(date.clock)"
        case .running: ""
        }
    }

    private var detail: String {
        switch gate {
        case .free(let left):
            left < store.state.freeLeft(at: now.date) - 1 ? "Then your challenge closes the door." : "Your free time today. No need to knock."
        case .open(let most): "Knock 3 times on the screen. Up to \(count(most, "minute"))\(store.state.passesLeft == 1 ? "" : " each")."
        case .waiting: "A short rest between passes. \(count(store.state.passesLeft, "pass", "passes")) left."
        case .done: "That was enough for today."
        case .bedtime: "\(store.state.settings.keeperName) is asleep. You should be too."
        // The challenge has a screen of its own.
        case .running, .held: ""
        }
    }

    // MARK: Problems

    private struct Problem {
        let text: String
        var step: SetupStep?
    }

    private var problem: Problem? {
        if let text = store.storageProblem { return Problem(text: text) }
        switch door.signal {
        case .alarmOnly: return Problem(text: "Notifications are off, so I can't come when your time is up.", step: .alarm)
        case .noticeOnly, .nothing: return Problem(text: "Alarms are off, so nothing rings when your time is up.", step: .alarm)
        case .alarm, nil: break
        }
        return switch store.state.doorProblem {
        case .neverOpened: Problem(text: "Your door is not connected yet.", step: .door)
        case .neverClosed: Problem(text: "I can't see yet when you close an app.", step: .door)
        case .neverNoticed: Problem(text: "I can't come yet when your time is up.", step: .door)
        case .closingWrong: Problem(text: "One automation is set up wrong.", step: .door)
        case nil: nil
        }
    }

    private func warning(_ problem: Problem) -> some View {
        Button {
            if let step = problem.step { go(.edit(step)) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Color.alert)
                Text(problem.text).multilineTextAlignment(.leading)
                if problem.step != nil { Text("Fix").font(.label) }
            }
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.field, in: .rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .padding(.top, 16)
        .accessibilityIdentifier("warning")
    }

    // MARK: Inside

    private func inside(_ pass: Pass) -> some View {
        let app = store.state.app(of: pass)
        let left = pass.end.timeIntervalSince(now.date)
        return Page(background: .clear, ink: .white, isDark: store.state.place.look.isNight) {} content: {
            VStack(spacing: 0) {
                Spacer(minLength: 200)
                headline(
                    count(Int((left / 60).rounded(.up)), "minute") + " left",
                    app?.url == nil ? "Open \(pass.app) yourself now." : "The sun sets when your pass ends.",
                    color: .soft
                )
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        } bottom: {
            if let app, app.url != nil {
                Button("Open \(pass.app)") { Task { await door.show(app) } }.buttonStyle(BigButton(kind: .soft))
            }
            Button("Finish early") { store.change { $0.finishPass(now: Clock.now.date) } }
                .buttonStyle(BigButton(kind: .outline))
        }
        .background {
            Scenery(sunHeight: left / pass.end.timeIntervalSince(pass.start), lift: 0.15)
                .ignoresSafeArea()
                .accessibilityHidden(true)
        }
    }
}

/// Asks which app the emergency pass is for. Shows nothing once it is used.
struct EmergencyButton: View {
    var whenOpened: () -> Void = {}

    private let store = CoachStore.shared
    private let door = Door.shared
    @State private var isAsking = false

    var body: some View {
        if store.state.hasEmergencyPass, !store.state.apps.isEmpty {
            Button("Emergency pass, 1 left") { isAsking = true }
                .confirmationDialog("Use your emergency pass?", isPresented: $isAsking, titleVisibility: .visible) {
                    ForEach(store.state.apps) { app in
                        Button("Open \(app.name)") {
                            whenOpened()
                            door.open(app, minutes: Rules.emergencyMinutes, isEmergency: true)
                        }
                    }
                } message: {
                    Text("\(Rules.emergencyMinutes) minutes, once a day." + (store.state.runningWeek != nil && store.state.countsToday ? " Today earns nothing then." : ""))
                }
        }
    }
}
