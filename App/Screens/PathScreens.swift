import CoachCore
import SwiftUI

/// The shape of the path. A level is a stop, and the numbers between are on the way.
private enum Trail {
    nonisolated static let size = CGSize(width: 360, height: 100 + Double(Rules.pathEnd) * 96)
    nonisolated static let top = 100.0
    nonisolated static let step = 96.0

    nonisolated static func spot(_ level: Double) -> CGPoint {
        CGPoint(x: 180 + 78 * sin(level * 1.15), y: top + (Double(Rules.pathEnd) - level + 0.5) * step)
    }
}

/// The line from the start to a level.
private struct TrailLine: Shape {
    var level: Double

    nonisolated var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    nonisolated func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: Trail.spot(0.4))
            for t in stride(from: 0.4, to: max(0.4, level), by: 1.0 / 12) { path.addLine(to: Trail.spot(t)) }
            path.addLine(to: Trail.spot(max(0.4, level)))
        }
    }
}

/// Keeps something on the path, also while it moves.
private struct OnTrail: ViewModifier, Animatable {
    var level: Double

    nonisolated var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func body(content: Content) -> some View {
        content.position(Trail.spot(level))
    }
}

/// The land at the top of the path is the farthest away.
private struct Land: Shape {
    let index: Int

    nonisolated func path(in rect: CGRect) -> Path {
        let isLast = index == Place.allCases.count - 1
        let top = isLast ? 0 : Trail.spot(Double(index * 5 + 5)).y - 44
        let bottom = index == 0 ? Trail.size.height : Trail.spot(Double(index * 5)).y + 16
        return Path { path in
            path.move(to: CGPoint(x: 0, y: top))
            if isLast {
                path.addLine(to: CGPoint(x: 360, y: top))
            } else {
                path.addQuadCurve(to: CGPoint(x: 180, y: top), control: CGPoint(x: 90, y: top - 34))
                path.addQuadCurve(to: CGPoint(x: 360, y: top), control: CGPoint(x: 270, y: top + 34))
            }
            path.addLine(to: CGPoint(x: 360, y: bottom))
            path.addLine(to: CGPoint(x: 0, y: bottom))
            path.closeSubpath()
        }
    }
}

/// The way from the hills to the stars, with the gatekeeper on it.
struct PathScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Where the gatekeeper stands. Goes on to the level of now when the screen opens.
    @State private var walked = Double(min(CoachStore.shared.state.seenLevel, Rules.pathEnd))

    @State private var scroll = ScrollPosition()

    private var end: Int { min(store.state.level, Rules.pathEnd) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Back") { go(.home) }.buttonStyle(LinkButton(color: .ink))
                Spacer()
                Button("Compare") { go(.card) }.buttonStyle(LinkButton())
            }
            .frame(minHeight: 44)
            .padding(.horizontal, 18)
            GeometryReader { space in
                let scale = space.size.width / Trail.size.width
                ScrollView {
                    map.frame(width: space.size.width, height: Trail.size.height * scale)
                }
                .scrollPosition($scroll)
                .task {
                    let last = max(0, Trail.size.height * scale - space.size.height)
                    await walk { min(last, max(0, Trail.spot($0).y * scale - space.size.height / 2)) }
                }
            }
            VStack(spacing: 8) {
                LevelBar()
                Text(next.map { "Next: \($0)" } ?? "The end of the path. Levels go on.")
                    .foregroundStyle(Color.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { go(.wardrobe) } label: {
                    HStack(spacing: 10) {
                        Text("Wardrobe")
                        Coins(amount: store.state.coins)
                    }
                }
                .buttonStyle(BigButton(kind: .soft))
                .accessibilityLabel("Wardrobe")
            }
            .padding(.horizontal, 28)
            .padding(.top, 14)
            .padding(.bottom, 16)
        }
        .font(.copy)
        .foregroundStyle(Color.ink)
        .background(Color.sand.ignoresSafeArea())
        .preferredColorScheme(.light)
    }

    private var next: String? {
        let last = Honor.allCases.map(\.level).max() ?? Rules.pathEnd
        guard store.state.level < last else { return nil }
        return (store.state.level + 1...last).lazy
            .compactMap { level in Stop(level: level).names.first.map { "\($0), level \(level)" } }
            .first
    }

    /// `middle` says how far to scroll to have a level in the middle.
    private func walk(_ middle: (Double) -> Double) async {
        let from = Int(walked)
        scroll.scrollTo(y: middle(walked))
        guard from < end else { return await arrive() }
        try? await Task.sleep(for: .seconds(0.6))
        // Leaving in the middle is fine: the rest of the way is walked next time.
        guard !Task.isCancelled else { return }
        let seconds = min(4, Double(end - from) * 0.9)
        withAnimation(reduceMotion ? nil : .easeInOut(duration: seconds)) {
            walked = Double(end)
            scroll.scrollTo(y: middle(Double(end)))
        }
        try? await Task.sleep(for: .seconds(reduceMotion ? 0 : seconds))
        guard !Task.isCancelled else { return }
        Sounds.play(.yes)
        await arrive()
    }

    /// A new title gets a moment of its own.
    private func arrive() async {
        guard store.state.seenLevel < store.state.level || store.state.lessMinutes != nil else { return }
        try? await Task.sleep(for: .seconds(0.7))
        guard !Task.isCancelled else { return }
        let title = store.state.newTitle
        store.change { $0.seePath() }
        if title != nil { go(.honor) } else if store.state.lessMinutes != nil { go(.less) }
    }

    // MARK: Map

    private var map: some View {
        Drawing(size: Trail.size) {
            ZStack(alignment: .topLeading) {
                Group {
                    ForEach(Array(Place.allCases.enumerated().reversed()), id: \.offset) { i, place in land(i, place) }
                    TrailLine(level: Double(Rules.pathEnd))
                        .stroke(Color.field.opacity(0.5), style: StrokeStyle(lineWidth: 15, lineCap: .round, dash: [1, 24]))
                    TrailLine(level: walked)
                        .stroke(Color.field, style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
                    ForEach((1...Rules.pathEnd).reversed(), id: \.self) { level in stop(Stop(level: level)) }
                }
                .accessibilityHidden(true)
                Knox(mood: .yes)
                    .frame(width: 66, height: 77)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("You are on level \(store.state.level)")
                    .accessibilityIdentifier("walker")
                    .offset(y: -32)
                    .modifier(OnTrail(level: walked))
            }
            .frame(width: Trail.size.width, height: Trail.size.height)
        }
        .clipped()
    }

    @ViewBuilder
    private func land(_ i: Int, _ place: Place) -> some View {
        let middle = Trail.spot(Double(i * 5) + 2.5)
        Land(index: i).fill(i >= 5 ? place.look.deep : place.look.far)
        Picture(pieces: i == 0 ? Visitor.balloon.pieces : place.pieces)
            .frame(width: 70, height: 70)
            .position(x: middle.x > 180 ? 49 : 311, y: middle.y)
    }

    private func stop(_ stop: Stop) -> some View {
        let spot = Trail.spot(Double(stop.level)), isIn = stop.level <= end, isLeft = spot.x > 180
        // Up to the edge of the screen, with a little air.
        let room = min(170, (isLeft ? spot.x : 360 - spot.x) - 54)
        return ZStack(alignment: .topLeading) {
            Ellipse().fill(Color.ink.opacity(0.16)).frame(width: 50, height: 40).position(x: spot.x, y: spot.y + 5)
            Ellipse().fill(isIn ? Color.sun : .field).frame(width: 50, height: 40).position(spot)
            if let title = stop.title {
                Ellipse().stroke(title.rim, lineWidth: 5).frame(width: 58, height: 48).position(spot)
            }
            Group {
                if stop.hasChest {
                    if Double(stop.level) != walked {
                        Picture(pieces: Treasure.chest).frame(width: 50, height: 50).position(x: spot.x, y: spot.y - 15)
                    }
                } else if stop.place != nil {
                    Key().scaleEffect(0.36).position(spot)
                } else {
                    Text("\(stop.level)").font(.custom("Outfit-SemiBold", fixedSize: 17)).position(spot)
                }
            }
            .opacity(isIn ? 1 : 0.6)
            VStack(alignment: isLeft ? .trailing : .leading, spacing: 0) {
                ForEach(stop.names, id: \.self) { name in
                    Text(name).font(.custom("Outfit-SemiBold", fixedSize: 16)).lineLimit(1).minimumScaleFactor(0.6)
                }
                if stop.names.isEmpty, stop.level > 1 {
                    HStack(spacing: 4) {
                        Picture(pieces: Treasure.coin).frame(width: 18, height: 18)
                        Text("\(Rules.coins(level: stop.level))").font(.custom("Outfit-Regular", fixedSize: 15))
                    }
                }
            }
            .foregroundStyle(stop.level > 20 ? Color.field : .ink)
            .opacity(isIn ? 1 : 0.75)
            .frame(width: room, alignment: isLeft ? .trailing : .leading)
            .position(x: spot.x + (isLeft ? -44 - room / 2 : 44 + room / 2), y: spot.y)
        }
    }

    /// What there is on one level.
    private struct Stop {
        let level: Int

        var hasChest: Bool { Rules.hasChest(level) }
        private var coins: Int { Rules.coins(level: level) }
        private var rank: Rank? { level > 1 ? Rank.allCases.first { $0.level == level } : nil }
        var place: Place? { level > 1 ? Place.allCases.first { $0.level == level } : nil }
        var title: Honor? { Honor.allCases.first { $0.level == level } }
        var names: [String] { [place?.name, title?.name, rank.map { "\($0.name) costumes" }, hasChest ? "\(coins) coins" : nil].compactMap(\.self) }
    }
}

/// A title on a piece of metal. The finest two shine.
struct TitleBadge: View {
    let title: Honor
    var isBig = false
    var isStill = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: isBig ? 10 : 7) {
            Image(systemName: "star.fill").font(.system(size: isBig ? 20 : 13)).accessibilityHidden(true)
            Text(title.name).font(isBig ? .custom("Outfit-SemiBold", size: 25, relativeTo: .title) : .label)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(title.ink)
        .padding(.horizontal, isBig ? 24 : 14)
        .padding(.vertical, isBig ? 11 : 6)
        .background { LinearGradient(colors: title.metal, startPoint: .topLeading, endPoint: .bottomTrailing) }
        .overlay { if title.shines, !isStill, !reduceMotion { shine } }
        .clipShape(.capsule)
        .overlay { Capsule().strokeBorder(.white.opacity(0.55), lineWidth: 1.5) }
        .shadow(color: .ink.opacity(0.2), radius: 3, y: 2)
    }

    /// Light that runs over the metal and then rests a while.
    private var shine: some View {
        TimelineView(.animation) { context in
            GeometryReader { space in
                let every = title == .diamond ? 2.0 : 3.2
                let time = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: every) / every
                LinearGradient(colors: [.clear, .white.opacity(0.85), .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 50)
                    .rotationEffect(.degrees(15))
                    .scaleEffect(y: 2)
                    .offset(x: -60 + (space.size.width + 70) * min(1, time * 1.8))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private extension Honor {
    var shines: Bool { self == .gold || self == .diamond }

    var metal: [Color] {
        switch self {
        case .bronze: [Color(hex: 0xEDBE95), Color(hex: 0xC68650)]
        case .silver: [Color(hex: 0xF6F7FA), Color(hex: 0xAEB6C5)]
        case .gold: [Color(hex: 0xFDEBB0), Color(hex: 0xDDA83E)]
        case .diamond: [Color(hex: 0xD9F6FF), Color(hex: 0x9BD0F2), Color(hex: 0xD3C2F8), Color(hex: 0xFBD9EE)]
        }
    }

    var ink: Color {
        switch self {
        case .bronze: Color(hex: 0x3F2310)
        case .silver: Color(hex: 0x2A303C)
        case .gold: Color(hex: 0x4A3208)
        case .diamond: Color(hex: 0x22304E)
        }
    }

    /// Around its stop on the path.
    var rim: Color {
        switch self {
        case .bronze: Color(hex: 0xA9652F)
        case .silver: Color(hex: 0x8D95AB)
        case .gold, .diamond: Color(hex: 0xC98F22)
        }
    }
}

/// Every tenth level is celebrated.
struct HonorScreen: View {
    let title: Honor
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false

    var body: some View {
        Page {} content: {
            VStack(spacing: 8) {
                Spacer(minLength: 0)
                ZStack {
                    Knox(mood: .yes)
                    if !reduceMotion { Burst() }
                }
                .frame(maxHeight: 260)
                .accessibilityHidden(true)
                Spacer(minLength: 0)
                TitleBadge(title: title, isBig: true)
                    .scaleEffect(hasLanded ? 1 : 0.2)
                    .opacity(hasLanded ? 1 : 0)
                    .padding(.bottom, 14)
                Text(store.state.settings.userName.isEmpty ? "You earned it!" : "You earned it, \(store.state.settings.userName)!")
                    .font(.heading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                Text(title.praise).font(.lead).foregroundStyle(Color.muted).accessibilityIdentifier("detail")
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        } bottom: {
            Button("Keep going") { go(store.state.lessMinutes == nil ? .path : .less) }.buttonStyle(BigButton())
        }
        .onAppear { withAnimation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.5).delay(0.3)) { hasLanded = true } }
        .sensoryFeedback(.success, trigger: hasLanded)
    }
}

/// The point of it all: a little less free time, offered on the way up.
struct LessScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared

    var body: some View {
        // Stays the same while the screen fades out after the answer.
        Offered(minutes: store.state.lessMinutes, now: store.state.settings.freeMinutes) { isYes in
            store.change { $0.answerLess(isYes, now: Clock.now.date) }
            if isYes { Sounds.play(.key) }
            go(.path)
        }
    }

    private struct Offered: View {
        @State var minutes: Int?
        @State var now: Int
        let answer: (Bool) -> Void

        var body: some View {
            Page {} content: {
                VStack(spacing: 8) {
                    Spacer(minLength: 0)
                    Knox(mood: .yes).frame(maxHeight: 250).accessibilityHidden(true)
                    Spacer(minLength: 0)
                    Text("Ready for a little less?").font(.heading).accessibilityAddTraits(.isHeader).accessibilityIdentifier("title")
                    Text("You have come far with \(hours(now)). Try \(hours(minutes ?? now)) a day.\(now > 60 ? " Good days will bring more, too." : "")")
                        .font(.lead)
                        .foregroundStyle(Color.muted)
                        .accessibilityIdentifier("detail")
                    Text("+\(Rules.lessExperience) XP").font(.heading).foregroundStyle(Color.forest).padding(.top, 6)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 28)
                .padding(.bottom, 12)
            } bottom: {
                Button("Yes, \(hours(minutes ?? now)) a day") { answer(true) }.buttonStyle(BigButton())
                Button("Not now") { answer(false) }.buttonStyle(BigButton(kind: .soft))
            }
        }
    }
}
