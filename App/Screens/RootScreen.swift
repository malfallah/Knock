import CoachCore
import SwiftUI

/// Shows one screen at a time.
struct RootScreen: View {
    enum Place: Equatable { case home, checkIn(GatedApp), tree, grove, plant, rules, setup, apps, checkUp }

    private let store = CoachStore.shared
    @Bindable private var door = Door.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("didSetUp") private var didSetUp = false
    @State private var place = UserDefaults.standard.bool(forKey: "didSetUp") ? Place.home : .setup

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let now = Clock.now
            let gate = store.state.gate(at: now)
            screen(gate, now: now)
                // Decides whether the clock at the top is black or white.
                .preferredColorScheme(isNight(gate) ? .dark : .light)
                .onChange(of: now.day, initial: true) { old, new in
                    store.change { $0.advance(to: now) }
                    // Yesterday's answers are not valid today.
                    if old != new, didSetUp { go(.home) }
                }
                .onChange(of: store.state.gateCount) {
                    // Stopped at the gate: show the door, not what was left open
                    // before. A talk that is not decided decides for itself.
                    if didSetUp, !isTalking { go(.home) }
                }
                .onChange(of: door.needsLock) { _, needsLock in
                    if needsLock { Task { await door.passEnded() } }
                }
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
            if store.state.celebrated < store.state.grove.count {
                GroveScreen(go: go).transition(.opacity)
            } else {
                HomeScreen(gate: gate, now: now, go: go).transition(.opacity)
            }
        case .checkIn(let app): CheckInScreen(app: app, go: go).transition(.move(edge: .bottom).combined(with: .opacity))
        case .tree: TreeScreen(go: go).transition(.opacity)
        case .grove: GroveScreen(go: go).transition(.opacity)
        case .plant: PlantScreen(go: go).transition(.opacity)
        case .rules: RulesScreen(go: go).transition(.opacity)
        case .setup: SetupScreen(didSetUp: $didSetUp, go: go).transition(.opacity)
        case .apps: AppPicker(go: go).transition(.opacity)
        case .checkUp: CheckUpScreen(go: go).transition(.opacity)
        }
    }

    private func go(_ next: Place) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { place = next }
    }

    private var isTalking: Bool {
        if case .checkIn = place { true } else { false }
    }

    private func isNight(_ gate: Gate) -> Bool {
        guard place == .home, case .bedtime = gate else { return false }
        // A finished tree is shown first, by day.
        return store.state.celebrated == store.state.grove.count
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
