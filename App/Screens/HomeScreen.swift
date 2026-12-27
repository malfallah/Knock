import CoachCore
import SwiftUI

/// The door, and the one thing to do now.
struct HomeScreen: View {
    let gate: Gate
    let now: Moment
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    private let door = Door.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Page(background: isNight ? .night : .sand, ink: isNight ? .sand : .ink) {
            if pass == nil {
                Button("Tree") { go(.tree) }
                Spacer()
                Button("Rules") { go(.rules) }
            }
        } content: {
            VStack(spacing: 0) {
                Spacer(minLength: 8)
                DoorDrawing(view: view, openness: pass == nil ? 0 : 1, growth: store.state.tree?.growth ?? 0)
                    .animation(reduceMotion ? nil : .smooth(duration: 1.2), value: pass?.id)
                    .accessibilityElement()
                    .accessibilityLabel(doorLabel)
                Spacer(minLength: 24)
                Text(title)
                    .font(.heading)
                    .contentTransition(.numericText())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                Text(detail)
                    .foregroundStyle(isNight ? .sand : Color.muted)
                    .padding(.top, 8)
                    .accessibilityIdentifier("detail")
                if let problem = store.storageProblem {
                    Text(problem).padding(.top, 8)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        } bottom: {
            buttons
        }
        .buttonStyle(LinkButton(color: isNight ? .sand : .muted))
    }

    @ViewBuilder
    private var buttons: some View {
        if door.needsLock {
            Button("Lock with Foqos") { Task { await door.lockIfNeeded() } }
                .buttonStyle(BigButton(kind: isNight ? .outline : .soft))
        }
        switch gate {
        case .running(let pass):
            Button("Open \(pass.app)") { Task { await door.reopen(pass) } }
                // With Foqos this also lifts the block, if it closed too early.
                .disabled(!Variant.usesFoqos && store.state.app(of: pass)?.url == nil)
            Button("Finish early") { Task { await door.finish() } }
                .buttonStyle(BigButton(kind: .soft))
        case .open:
            Button("Check in") { checkIn() }
                .buttonStyle(BigButton())
                .disabled(door.isOpening)
        case .waiting, .done:
            EmergencyButton()
            Button("See your tree") { go(.tree) }
                .buttonStyle(BigButton(kind: .soft))
        case .bedtime:
            EmergencyButton().buttonStyle(BigButton(kind: .outline))
        }
    }

    private func checkIn() {
        let state = store.state
        let last = state.pass.flatMap { state.app(of: $0) }
        if let app = state.waitingApp ?? state.apps.first(where: { $0 == last }) ?? state.apps.first {
            go(.checkIn(app))
        } else {
            go(.apps)
        }
    }

    private var pass: Pass? {
        if case .running(let pass) = gate { pass } else { nil }
    }

    private var isNight: Bool {
        if case .bedtime = gate { true } else { false }
    }

    private var view: DoorDrawing.View {
        guard !isNight else { return .night }
        guard let pass else { return .day(sunHeight: 0.6) }
        return .day(sunHeight: pass.end.timeIntervalSince(now.date) / pass.end.timeIntervalSince(pass.start))
    }

    private var doorLabel: String {
        isNight ? "Night sky with a moon through an arch"
            : pass == nil ? "A closed door"
            : (store.state.tree?.growth ?? 0) > 0 ? "An open door with your tree behind it" : "An open door"
    }

    private var title: String {
        switch gate {
        case .running(let pass): count(Int((pass.end.timeIntervalSince(now.date) / 60).rounded(.up)), "minute") + " left"
        case .open: count(store.state.minutesLeft, "minute") + " left"
        case .waiting(let date): "Closed until \(date.clock)"
        case .done(let date), .bedtime(let date): "Closed until \(date.clock)"
        }
    }

    private var detail: String {
        switch gate {
        case .running(let pass):
            store.state.app(of: pass)?.url == nil
                ? "Open \(pass.app) yourself now" : "The sun sets when your pass ends"
        case .open(let most):
            "\(count(store.state.passesLeft, "pass", "passes")), up to \(count(most, "minute"))\(store.state.passesLeft == 1 ? "" : " each")"
        case .waiting:
            "A short rest between passes. \(count(store.state.passesLeft, "pass", "passes")) left."
        case .done: "That was enough for today."
        case .bedtime: "No passes at night. Sleep well."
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
                .disabled(door.isOpening)
                .confirmationDialog("Use your emergency pass?", isPresented: $isAsking, titleVisibility: .visible) {
                    ForEach(store.state.apps) { app in
                        Button("Open \(app.name)") {
                            whenOpened()
                            Task { await door.open(app, minutes: Rules.emergencyMinutes, isEmergency: true) }
                        }
                    }
                } message: {
                    Text("\(Rules.emergencyMinutes) minutes, once a day. Your tree does not grow today.")
                }
        }
    }
}
