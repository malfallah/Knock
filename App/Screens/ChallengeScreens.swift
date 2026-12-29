import CoachCore
import SwiftUI

/// How many keys there are, with a small gold key.
struct KeyCount: View {
    let number: Int

    var body: some View {
        HStack(spacing: 7) {
            Key().scaleEffect(0.22).frame(width: 29, height: 14)
            Text("\(number)").contentTransition(.numericText())
        }
    }
}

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
                Text("Level \(store.state.level)").font(.label)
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
        .accessibilityElement()
        .accessibilityLabel("Level \(store.state.level), \(done) of \(Rules.levelSize) experience")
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
                        Keyhole().fill(CoachStore.shared.state.coat.color)
                        Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white).offset(y: -5)
                    } else {
                        Keyhole().fill(i < days.count ? Color.ink.opacity(0.12) : Color.field)
                        if i == today {
                            Keyhole().stroke(CoachStore.shared.state.coat.color, style: StrokeStyle(lineWidth: 3, lineJoin: .round))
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

    var body: some View {
        Page {
            Button("Back") { go(.home) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
            Button("Level \(store.state.level)") { go(.places) }.buttonStyle(LinkButton())
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                if let week = store.state.runningWeek { running(week) } else { choice }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        } bottom: {
            if store.state.runningWeek == nil {
                Button("Start") { store.change { $0.startWeek(picked, now: Clock.now) } }.buttonStyle(BigButton())
            }
        }
        .sensoryFeedback(.selection, trigger: picked)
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
        return used + "Today is worth \(store.state.experience(for: week.challenge, goal: week.goal)) XP in the morning."
    }

    // MARK: Choice

    @ViewBuilder
    private var choice: some View {
        Spacer(minLength: 0)
        Knox().frame(maxHeight: 170).frame(maxWidth: .infinity)
        Spacer(minLength: 0)
        title("Pick your week")
        Text("Good days earn experience, and less screen time earns more. Every level is \(Rules.levelKeys) keys.")
            .font(.lead)
            .foregroundStyle(Color.muted)
            .padding(.bottom, 8)
        ForEach(Challenge.allCases, id: \.self) { challenge in option(challenge) }
    }

    private func option(_ challenge: Challenge) -> some View {
        let isOn = picked == challenge
        return Button { picked = challenge } label: {
            HStack(spacing: 14) {
                Image(systemName: challenge.symbol).imageScale(.large).frame(width: 30)
                    .foregroundStyle(isOn ? Color.sun : .forest)
                VStack(alignment: .leading, spacing: 1) {
                    Text(challenge.name).font(.label)
                    Text(challenge.rule(store.state.nextGoal)).font(.small).opacity(0.85)
                }
                Spacer(minLength: 0)
                Text("+\(store.state.experience(for: challenge, goal: store.state.nextGoal)) XP").font(.small)
            }
            .foregroundStyle(isOn ? .white : Color.ink)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 66)
            .background(isOn ? Color.forest : .field, in: .rect(cornerRadius: 24))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(challenge.name)
        .accessibilityValue("\(challenge.rule(store.state.nextGoal)), \(store.state.experience(for: challenge, goal: store.state.nextGoal)) experience a day")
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
            Button("Use your keys") { leave(to: .places) }.buttonStyle(BigButton())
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
        let earned = "\(count(week.goodDays, "good day")), \(week.experience) XP."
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
private struct Burst: View {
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

/// What keys open: places behind the door, and colors for the gatekeeper.
struct PlacesScreen: View {
    let go: (RootScreen.Place) -> Void

    private enum Wish: Equatable {
        case place(Place), coat(Coat)

        var name: String {
            switch self {
            case .place(let place): place.name
            case .coat(let coat): coat.name
            }
        }

        var price: Int {
            switch self {
            case .place(let place): place.price
            case .coat(let coat): coat.price
            }
        }
    }

    private let store = CoachStore.shared
    @State private var wish: Wish?
    @State private var isAsking = false
    @State private var note: String?

    var body: some View {
        Page {
            Button("Back") { go(.home) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
            Button("Challenge") { go(.challenge) }.buttonStyle(LinkButton())
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Behind the door").font(.heading).accessibilityAddTraits(.isHeader).accessibilityIdentifier("title")
                Text("You have \(count(store.state.keys, "key")).")
                    .font(.lead)
                    .foregroundStyle(Color.muted)
                    .accessibilityIdentifier("detail")
                LevelBar().padding(.top, 8)
                if let note { Text(note).foregroundStyle(Color.alert).accessibilityIdentifier("note") }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 14) {
                    ForEach(Place.allCases, id: \.self) { place in
                        item(.place(place), has: store.state.has(place), isOn: store.state.place == place) {
                            Window(sunHeight: 1, place: place)
                        }
                    }
                }
                .padding(.top, 14)
                Text("Colors").font(.label).padding(.top, 18)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)) {
                    ForEach(Coat.allCases, id: \.self) { coat in
                        item(.coat(coat), has: store.state.has(coat), isOn: store.state.coat == coat) {
                            Knox(tint: coat.color, isStill: true)
                        }
                    }
                }
                Text(visitors).foregroundStyle(Color.muted).padding(.top, 14)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 16)
        } bottom: {
            ShareLink(item: "I'm on level \(store.state.level) with \(store.state.experience) XP in Knock. Which level are you?") {
                Text("Compare with a friend")
            }
            .buttonStyle(BigButton(kind: .soft))
        }
        .confirmationDialog(wish.map { "\($0.name) for \(count($0.price, "key"))?" } ?? "", isPresented: $isAsking, titleVisibility: .visible) {
            if let wish {
                Button(buttonText(wish)) { take(wish) }
            }
        }
        .sensoryFeedback(.success, trigger: store.state.keys)
    }

    private func buttonText(_ wish: Wish) -> String {
        if case .place = wish { return "Open for \(count(wish.price, "key"))" }
        return "Wear it for \(count(wish.price, "key"))"
    }

    private func item(_ wish: Wish, has: Bool, isOn: Bool, @ViewBuilder picture: () -> some View) -> some View {
        Button { tap(wish, has: has) } label: {
            VStack(spacing: 3) {
                picture().opacity(has ? 1 : 0.5)
                Text(wish.name).font(.small).lineLimit(1).minimumScaleFactor(0.7)
                Group {
                    if isOn {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.forest)
                    } else if has {
                        Text("Yours").foregroundStyle(Color.muted)
                    } else {
                        KeyCount(number: wish.price)
                    }
                }
                .font(.small)
                .frame(minHeight: 20)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(has ? wish.name : "\(wish.name), \(count(wish.price, "key"))")
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }

    private func tap(_ wish: Wish, has: Bool) {
        note = nil
        if has { return take(wish) }
        let missing = wish.price - store.state.keys
        guard missing <= 0 else {
            note = "\(wish.name) needs \(count(missing, "more key"))."
            return
        }
        self.wish = wish
        isAsking = true
    }

    private func take(_ wish: Wish) {
        store.change {
            switch wish {
            case .place(let place): $0.choose(place, now: Clock.now.date)
            case .coat(let coat): $0.choose(coat, now: Clock.now.date)
            }
        }
    }

    private var visitors: String {
        let here = store.state.visitors.map(\.name)
        let next = here.count < Visitor.allCases.count ? "A perfect week brings \(here.isEmpty ? "a" : "another") visitor." : ""
        return here.isEmpty ? next : "In your sky: \(here.formatted()). \(next)"
    }
}
