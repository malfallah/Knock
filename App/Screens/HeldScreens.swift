import CoachCore
import SwiftUI

/// Opening an app now would break the challenge, so the gatekeeper stands in the way.
struct HeldScreen: View {
    let until: Date
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @State private var hasStayed = false

    var body: some View {
        Page {
            Button("Level \(store.state.level)") { go(.path) }
            Spacer()
            #if TESTVERSION
            DemoButton(go: go)
            Spacer()
            #endif
            Button("Settings") { go(.settings) }
        } content: {
            VStack(spacing: 8) {
                Spacer(minLength: 0)
                Knox(mood: hasStayed ? .yes : .doubt).frame(maxHeight: 260)
                Spacer(minLength: 0)
                if let week = store.state.runningWeek {
                    WeekRow(days: week.days, today: week.days.count).frame(height: 48).padding(.bottom, 14)
                    Text(hasStayed ? "That was strong\(name)." : title(week))
                        .font(.heading)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("title")
                    Text(hasStayed ? "See you at \(until.clock)." : detail(week))
                        .font(.lead)
                        .foregroundStyle(Color.muted)
                        .accessibilityIdentifier("detail")
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        } bottom: {
            if hasStayed {
                EmergencyButton()
            } else {
                Button("I keep my word") {
                    Sounds.play(.yes)
                    withAnimation { hasStayed = true }
                }
                .buttonStyle(BigButton())
                Button("Open it anyway") { go(.giveUp(store.state.waitingApp)) }
            }
        }
        .buttonStyle(LinkButton())
        .sensoryFeedback(.success, trigger: hasStayed)
    }

    private var name: String {
        store.state.settings.userName.isEmpty ? "" : ", \(store.state.settings.userName)"
    }

    /// The longer it goes, the more there is to lose.
    private func title(_ week: Week) -> String {
        switch week.days.count {
        case 0: "You just promised this"
        case 6: "One day before the end?"
        case let days where week.goodDays == days: "\(count(days, "good day")), and now this?"
        default: "You gave your word\(name)"
        }
    }

    private func detail(_ week: Week) -> String {
        "\(week.challenge.rule(week.goal)). If you open \(store.state.waitingApp?.name ?? "an app") now, the whole challenge is over."
    }
}

/// Everyone may leave a challenge. But nobody does it without knowing what it costs.
struct GiveUpScreen: View {
    /// What was about to be opened.
    let app: GatedApp?
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    private static let pause = 10
    /// Seconds until leaving is possible. Nil before the first question was answered.
    @State private var left: Int?

    var body: some View {
        Page {} content: {
            VStack(spacing: 8) {
                Spacer(minLength: 0)
                Knox(mood: left == nil ? .no : .thinking).frame(maxHeight: 220).accessibilityHidden(true)
                Spacer(minLength: 0)
                Text(left == nil ? "Is it worth all this?" : "Breathe with me")
                    .font(.heading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                if let left {
                    Text("Is it a real need, or just a habit? You decide in a moment.").font(.lead).foregroundStyle(Color.muted)
                    Text(left > 0 ? "\(left)" : " ").font(.heading).contentTransition(.numericText()).padding(.top, 6)
                } else {
                    costs
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        } bottom: {
            Button("No, I stay") {
                Sounds.play(.yes)
                go(.home)
            }
            .buttonStyle(BigButton())
            if let left {
                Button("Leave the challenge", action: leave).disabled(left > 0)
            } else {
                Button("Yes, I give up") { left = Self.pause }
            }
        }
        .buttonStyle(LinkButton())
        .task(id: left) {
            guard let left, left > 0 else { return }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            withAnimation { self.left = left - 1 }
        }
    }

    private var costs: some View {
        let state = store.state, week = state.runningWeek, days = week?.days.count ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            if let good = week?.goodDays, good > 0 { cost("Your \(count(good, "good day")) of this week end here") }
            cost("\(state.stake.experience) XP\(state.stake.coins > 0 ? " and \(count(state.stake.coins, "coin"))" : "") are gone")
            cost("No new challenge for \(count(Rules.challengeDays - days, "day"))")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.field, in: .rect(cornerRadius: 24))
        .padding(.top, 8)
    }

    private func cost(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "xmark.circle.fill").foregroundStyle(Color.alert).accessibilityHidden(true)
            Text(text).multilineTextAlignment(.leading)
        }
    }

    private func leave() {
        store.change { $0.leaveWeek(now: Clock.now) }
        go(.home)
        // With free time left the way is open. Otherwise it is time to knock.
        if let app, case .free = store.state.gate(at: Clock.now) { Task { await Door.shared.show(app) } }
    }
}
