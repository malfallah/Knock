import CoachCore
import SwiftUI

/// Shows one screen at a time.
struct RootScreen: View {
    enum Place: Equatable {
        case home, checkIn(GatedApp), challenge, giveUp(GatedApp?), less, path, honor, wardrobe, card, settings, setup, edit(SetupStep), checkUp
        #if TESTVERSION
        case demo
        #endif
    }

    private let store = CoachStore.shared
    @Bindable private var door = Door.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Counts the talks. Without it, a quick second knock could bring back the
    /// old talk while it is still fading out.
    @State private var talks = 0
    @State private var place = CoachStore.shared.state.isSetUp ? Place.home : .setup

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let now = Clock.now
            let gate = store.state.gate(at: now)
            screen(gate, now: now)
                .onChange(of: store.state.day(at: now), initial: true) { old, new in
                    store.change { $0.advance(to: now) }
                    // Yesterday's answers are not valid today.
                    if old != new, store.state.isSetUp { go(.home) }
                }
                .onChange(of: store.state.gateCount) {
                    // Stopped at the gate: show the door, not what was left open
                    // before. A talk that is not decided decides for itself.
                    if store.state.isSetUp, !isTalking { go(.home) }
                }
                .onChange(of: store.state.timeUpCount) { if store.state.isSetUp { go(.home) } }
                .onChange(of: isOpen(gate)) { _, isOpen in
                    // The rules may close the gate in the middle of a talk.
                    if !isOpen, case .checkIn = place { go(.home) }
                }
        }
        .alert("Something went wrong", isPresented: hasProblem) {
            Button("OK") {}
        } message: {
            Text(door.problem ?? "")
        }
    }

    @ViewBuilder
    private func screen(_ gate: Gate, now: Moment) -> some View {
        switch place {
        case .home:
            if let week = store.state.finishedWeek {
                ResultScreen(week: week, go: go).transition(.opacity)
            } else if case .held(let until) = gate {
                HeldScreen(until: until, go: go).id(store.state.gateCount).transition(.opacity)
            } else {
                HomeScreen(gate: gate, now: now, go: go).transition(.opacity)
            }
        case .checkIn(let app): CheckInScreen(app: app, go: go).id(talks).transition(.move(edge: .bottom).combined(with: .opacity))
        case .challenge: ChallengeScreen(now: now, go: go).transition(.opacity)
        case .giveUp(let app): GiveUpScreen(app: app, go: go).transition(.opacity)
        case .less: LessScreen(go: go).transition(.opacity)
        case .path: PathScreen(go: go).transition(.opacity)
        case .honor: HonorScreen(title: store.state.title ?? .bronze, go: go).transition(.opacity)
        case .card: CardScreen(go: go).transition(.opacity)
        case .wardrobe: WardrobeScreen(go: go).transition(.opacity)
        case .settings: SettingsScreen(go: go).transition(.opacity)
        case .setup: SetupScreen(go: go).transition(.opacity)
        case .edit(let step): EditScreen(step: step, go: go).transition(.opacity)
        case .checkUp: CheckUpScreen(go: go).transition(.opacity)
        #if TESTVERSION
        case .demo: DemoScreen(go: go).transition(.opacity)
        #endif
        }
    }

    private func go(_ next: Place) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) {
            if case .checkIn = next, next != place { talks += 1 }
            place = next
        }
    }

    private var isTalking: Bool {
        if case .checkIn = place { true } else { false }
    }

    private func isOpen(_ gate: Gate) -> Bool {
        if case .open = gate { true } else { false }
    }

    private var hasProblem: Binding<Bool> {
        Binding { door.problem != nil } set: { if !$0 { door.problem = nil } }
    }
}

extension Date {
    /// As on the clock, like 6:30 AM.
    var clock: String { formatted(date: .omitted, time: .shortened) }
}

/// "1 minute", "2 minutes".
func count(_ number: Int, _ word: String, _ plural: String? = nil) -> String {
    "\(number) \(number == 1 ? word : plural ?? word + "s")"
}
