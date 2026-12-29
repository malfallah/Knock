import CoachCore
import SwiftUI

extension Challenge {
    var name: String {
        switch self {
        case .lighter: "Lighter week"
        case .fewer: "Knock less"
        case .evenings: "Calm evenings"
        }
    }

    func rule(_ goal: Goal) -> String {
        switch self {
        case .lighter: "At most \(hours(goal.minutes)) a day in your apps"
        case .fewer: goal.passes == 0 ? "Only your free time, no passes" : "At most \(count(goal.passes, "pass", "passes")) a day"
        case .evenings: "No app in the last \(goal.evening == 60 ? "hour" : hours(goal.evening)) before bedtime"
        }
    }

    var symbol: String {
        switch self {
        case .lighter: "hourglass"
        case .fewer: "hand.raised.fill"
        case .evenings: "moon.stars.fill"
        }
    }
}

/// The level, and how far it is to the next one.
struct LevelBar: View {
    private let store = CoachStore.shared

    var body: some View {
        let done = store.state.levelProgress
        VStack(spacing: 6) {
            HStack {
                Text("Level \(store.state.level)").font(.label).accessibilityIdentifier("level")
                Spacer()
                Text("\(done) of \(Rules.levelSize) XP").foregroundStyle(Color.muted).contentTransition(.numericText())
            }
            GeometryReader { space in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.field)
                    Capsule().fill(Color.sun)
                        .frame(width: max(space.size.height, space.size.width * Double(done) / Double(Rules.levelSize)))
                }
            }
            .frame(height: 12)
        }
    }
}

/// The week as seven keyholes. The good days are filled.
struct WeekRow: View {
    let days: [Bool]
    /// The day that counts now, if there is one.
    var today: Int?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<Rules.challengeDays, id: \.self) { i in
                let isGood = i < days.count && days[i]
                ZStack {
                    if isGood {
                        Keyhole().fill(Color.forest)
                        Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white).offset(y: -5)
                    } else {
                        Keyhole().fill(i < days.count ? Color.ink.opacity(0.12) : Color.field)
                        if i == today {
                            Keyhole().stroke(Color.forest, style: StrokeStyle(lineWidth: 3, lineJoin: .round))
                        }
                    }
                }
                .aspectRatio(Keyhole.size, contentMode: .fit)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(count(days.count(where: \.self), "good day")) of \(days.count) so far")
    }
}

/// The challenge of this week, or the choice of the next one.
struct ChallengeScreen: View {
    let now: Moment
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @State private var picked = Challenge.lighter
    @State private var isHard = false

    var body: some View {
        Page {
            Button("Back") { go(.home) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
            Button("Level \(store.state.level)") { go(.path) }.buttonStyle(LinkButton())
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                if let week = store.state.runningWeek { running(week) } else { choice }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        } bottom: {
            if store.state.runningWeek == nil {
                Button("Start") { store.change { $0.startWeek(picked, isHard: isHard, now: Clock.now) } }.buttonStyle(BigButton())
            }
        }
        .sensoryFeedback(.selection, trigger: picked)
        .sensoryFeedback(.selection, trigger: isHard)
    }

    // MARK: Running

    @ViewBuilder
    private func running(_ week: Week) -> some View {
        let isGood = store.state.isTodayGood(at: now.date), counts = store.state.countsToday
        Spacer(minLength: 0)
        Knox(mood: !counts || isGood ? .yes : .listening).frame(maxHeight: 230).frame(maxWidth: .infinity)
        Spacer(minLength: 0)
        WeekRow(days: week.days, today: counts ? week.days.count : nil).frame(height: 48).padding(.bottom, 14)
        title(counts ? "Day \(week.days.count + 1) of \(Rules.challengeDays)" : "It starts tomorrow")
        Text(week.challenge.rule(week.goal) + ".").font(.lead)
        Text(status(week, isGood: isGood, counts: counts))
            .font(.lead)
            .foregroundStyle(Color.muted)
            .accessibilityIdentifier("status")
    }

    private func status(_ week: Week, isGood: Bool, counts: Bool) -> String {
        guard counts else { return "Today was used up already, so all seven days are still ahead." }
        guard isGood else {
            return "Today earns nothing." + (week.days.count + 1 < Rules.challengeDays ? " Tomorrow is a new day." : "")
        }
        let used = week.challenge == .lighter ? "\(hours(store.state.usedMinutes(at: now.date))) so far. " : ""
        let coins = store.state.coins(for: week.challenge, goal: week.goal, isHard: week.isHard)
        return used + "Today is worth \(store.state.experience(for: week.challenge, goal: week.goal)) XP and \(count(coins, "coin"))."
    }

    // MARK: Choice

    @ViewBuilder
    private var choice: some View {
        Spacer(minLength: 0)
        Knox().frame(maxHeight: 150).frame(maxWidth: .infinity)
        Spacer(minLength: 0)
        title("Pick your week")
        Text("Every good day pays experience and coins. Less screen time pays more.")
            .font(.lead)
            .foregroundStyle(Color.muted)
            .padding(.bottom, 6)
        HStack(spacing: 4) {
            mode("Normal", isOn: !isHard) { isHard = false }
            mode("Hard", isOn: isHard) { isHard = true }
        }
        .padding(4)
        .background(Color.field, in: .capsule)
        ForEach(Challenge.allCases, id: \.self) { challenge in option(challenge) }
    }

    private func mode(_ name: String, isOn: Bool, choose: @escaping () -> Void) -> some View {
        Button(action: choose) {
            HStack(spacing: 6) {
                Text(name).font(.label)
                if name == "Hard" {
                    Picture(pieces: Treasure.coin).frame(width: 19, height: 19)
                    Text("×2").font(.small)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isOn ? Color.soft : .clear, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityHint(name == "Hard" ? "Asks for more and pays double" : "")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func option(_ challenge: Challenge) -> some View {
        let isOn = picked == challenge, goal = store.state.nextGoal(isHard: isHard)
        let experience = store.state.experience(for: challenge, goal: goal)
        let coins = store.state.coins(for: challenge, goal: goal, isHard: isHard)
        return Button { picked = challenge } label: {
            HStack(spacing: 14) {
                Image(systemName: challenge.symbol).imageScale(.large).frame(width: 30)
                    .foregroundStyle(isOn ? Color.sun : .forest)
                VStack(alignment: .leading, spacing: 1) {
                    Text(challenge.name).font(.label)
                    Text(challenge.rule(goal)).font(.small).opacity(0.85)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(experience) XP")
                    HStack(spacing: 4) {
                        Picture(pieces: Treasure.coin).frame(width: 16, height: 16)
                        Text("\(coins)")
                    }
                }
                .font(.small)
            }
            .foregroundStyle(isOn ? .white : Color.ink)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 66)
            .background(isOn ? Color.forest : .field, in: .rect(cornerRadius: 24))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(challenge.name)
        .accessibilityValue("\(challenge.rule(goal)), \(experience) experience and \(count(coins, "coin")) a day")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func title(_ text: String) -> some View {
        Text(text).font(.heading).accessibilityAddTraits(.isHeader).accessibilityIdentifier("title")
    }
}

/// What came out of the week. Shown once.
struct ResultScreen: View {
    let week: Week
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false

    var body: some View {
        Page {} content: {
            VStack(spacing: 8) {
                Spacer(minLength: 0)
                ZStack {
                    Window(sunHeight: 1).opacity(week.isPerfect ? 1 : 0)
                    if !week.isPerfect { Knox(mood: week.goodDays > 0 ? .yes : .listening) }
                    if week.isPerfect, !reduceMotion { Burst() }
                }
                .frame(maxHeight: 300)
                .scaleEffect(hasLanded ? 1 : 0.8)
                .accessibilityHidden(true)
                Spacer(minLength: 0)
                WeekRow(days: week.days).frame(height: 48).padding(.bottom, 14)
                Text(title)
                    .font(.heading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                Text(detail).font(.lead).foregroundStyle(Color.muted)
                LevelBar().padding(.top, 10)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        } bottom: {
            Button("Walk the path") { leave(to: .path) }.buttonStyle(BigButton())
            Button("Next challenge") { leave(to: .challenge) }.buttonStyle(BigButton(kind: .soft))
        }
        .onAppear { withAnimation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.4)) { hasLanded = true } }
        .sensoryFeedback(.success, trigger: hasLanded)
    }

    private var title: String {
        let name = store.state.settings.userName
        guard week.isPerfect else { return week.goodDays > 0 ? "Week over" : "A new week, a new try" }
        return name.isEmpty ? "What a week!" : "What a week, \(name)!"
    }

    private var detail: String {
        let earned = "\(count(week.goodDays, "good day")), \(week.experience) XP, \(count(week.coins, "coin"))."
        // Only the first weeks bring someone new.
        guard week.isPerfect, store.state.visitorIsNew, let visitor = store.state.visitors.last else { return earned }
        return earned + " And look, \(visitor.name) moved in."
    }

    private func leave(to place: RootScreen.Place) {
        store.change { $0.seeResult() }
        go(place)
    }
}

/// Dots of color that fly out once.
struct Burst: View {
    @State private var isOut = false
    private static let colors = [0xC96A45, 0xEDB84C, 0xE684AC, 0x4C7F58, 0xF2C879].map { Color(hex: $0) }

    var body: some View {
        ZStack {
            ForEach(0..<36, id: \.self) { i in
                let angle = Double(i) * 2.399
                let distance = 90 + Double(i * 37 % 110)
                Circle()
                    .fill(Self.colors[i % Self.colors.count])
                    .frame(width: 6 + Double(i % 4) * 3)
                    .offset(x: isOut ? cos(angle) * distance : 0, y: isOut ? sin(angle) * distance : 0)
                    .opacity(isOut ? 0 : 1)
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 2).delay(0.4)) { isOut = true } }
        .allowsHitTesting(false)
    }
}
