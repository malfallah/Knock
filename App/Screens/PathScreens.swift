import CoachCore
import SwiftUI

/// The shape of the path. A level is a stop, and the numbers between are on the way.
private enum Trail {
    nonisolated static let size = CGSize(width: 360, height: 2980)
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
        let isLast = index == 5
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

/// The way from the hills to the Moon, with the gatekeeper on it.
struct PathScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Where the gatekeeper stands. Goes on to the level of now when the screen opens.
    @State private var walked = Double(min(CoachStore.shared.state.seenLevel, Rules.pathEnd))

    private var end: Int { min(store.state.level, Rules.pathEnd) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Back") { go(.home) }.buttonStyle(LinkButton(color: .ink))
                Spacer()
                ShareLink(item: message) { Text("Compare") }.buttonStyle(LinkButton())
            }
            .frame(minHeight: 44)
            .padding(.horizontal, 18)
            ScrollViewReader { reader in
                ScrollView {
                    map.overlay {
                        // Something to scroll to for each level.
                        VStack(spacing: 0) {
                            Color.clear.frame(height: 1)
                            ForEach((1...Rules.pathEnd).reversed(), id: \.self) { level in
                                Color.clear.frame(maxHeight: .infinity).id(level)
                            }
                        }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
                .task { await walk(reader) }
            }
            VStack(spacing: 8) {
                LevelBar()
                Text(next.map { "Next: \($0)" } ?? "You walked the whole path.")
                    .foregroundStyle(Color.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Wardrobe") { go(.wardrobe) }.buttonStyle(BigButton(kind: .soft))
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

    private var message: String {
        "\(store.state.title.name), level \(store.state.level), \(store.state.experience) XP in Knock. Which level are you?"
    }

    private var next: String? {
        (store.state.level + 1..<max(store.state.level + 1, Rules.pathEnd + 1)).lazy.compactMap { Stop(level: $0).names.first }.first
    }

    private func walk(_ reader: ScrollViewProxy) async {
        let from = Int(walked)
        reader.scrollTo(from, anchor: .center)
        guard from < end else { return }
        try? await Task.sleep(for: .seconds(0.6))
        // Leaving in the middle is fine: the rest of the way is walked next time.
        guard !Task.isCancelled else { return }
        let seconds = min(4, Double(end - from) * 0.9)
        withAnimation(reduceMotion ? nil : .easeInOut(duration: seconds)) {
            walked = Double(end)
            reader.scrollTo(end, anchor: .center)
        }
        try? await Task.sleep(for: .seconds(reduceMotion ? 0 : seconds))
        guard !Task.isCancelled else { return }
        store.change { $0.seePath() }
        Sounds.play(.yes)
    }

    // MARK: Map

    private var map: some View {
        Drawing(size: Trail.size) {
            ZStack(alignment: .topLeading) {
                ForEach(Array(Place.allCases.enumerated().reversed()), id: \.offset) { i, place in land(i, place) }
                TrailLine(level: Double(Rules.pathEnd))
                    .stroke(Color.field.opacity(0.5), style: StrokeStyle(lineWidth: 15, lineCap: .round, dash: [1, 24]))
                TrailLine(level: walked)
                    .stroke(Color.field, style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
                ForEach((1...Rules.pathEnd).reversed(), id: \.self) { level in stop(Stop(level: level)) }
                Knox(mood: .yes)
                    .frame(width: 66, height: 77)
                    .offset(y: -32)
                    .modifier(OnTrail(level: walked))
            }
            .frame(width: Trail.size.width, height: Trail.size.height)
        }
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The path. You are on level \(store.state.level)")
    }

    @ViewBuilder
    private func land(_ i: Int, _ place: Place) -> some View {
        let middle = Trail.spot(Double(i * 5) + 2.5)
        Land(index: i).fill(i == 5 ? place.look.deep : place.look.far)
        Picture(pieces: i == 0 ? Visitor.balloon.pieces : place.pieces)
            .frame(width: 70, height: 70)
            .position(x: middle.x > 180 ? 49 : 311, y: middle.y)
    }

    private func stop(_ stop: Stop) -> some View {
        let spot = Trail.spot(Double(stop.level)), isIn = stop.level <= end, isLeft = spot.x > 180
        return ZStack(alignment: .topLeading) {
            Ellipse().fill(Color.ink.opacity(0.16)).frame(width: 50, height: 40).position(x: spot.x, y: spot.y + 5)
            Ellipse().fill(isIn ? Color.sun : .field).frame(width: 50, height: 40).position(spot)
            Group {
                if let costume = stop.costume {
                    if Double(stop.level) != walked {
                        Knox(outfit: .only(costume), isStill: true).frame(width: 54, height: 63).position(x: spot.x, y: spot.y - 26)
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
                    Text(name).font(.custom(name == stop.title ? "Outfit-Regular" : "Outfit-SemiBold", fixedSize: 16))
                }
            }
            .foregroundStyle(stop.level >= 20 ? Color.field : .ink)
            .opacity(isIn ? 1 : 0.75)
            .frame(width: 170, alignment: isLeft ? .trailing : .leading)
            .position(x: spot.x + (isLeft ? -129 : 129), y: spot.y)
        }
    }

    /// What there is on one level.
    private struct Stop {
        let level: Int

        var costume: Costume? { Costume.allCases.first { $0.level == level } }
        var place: Place? { level > 1 ? Place.allCases.first { $0.level == level } : nil }
        var title: String? { Honor.all.first { $0.level == level }.map { "“\($0.name)”" } }
        var names: [String] { [costume?.name, place?.name, title].compactMap(\.self) }
    }
}

/// Everything that can be worn, and the places behind the door.
struct WardrobeScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @State private var note: String?

    var body: some View {
        Page {
            Button("Back") { go(.path) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Wardrobe").font(.heading).accessibilityAddTraits(.isHeader).accessibilityIdentifier("title")
                Text("\(store.state.title.name), level \(store.state.level)")
                    .font(.lead)
                    .foregroundStyle(Color.muted)
                    .accessibilityIdentifier("detail")
                grid {
                    item("Just \(store.state.settings.keeperName)", level: 1, isOn: store.state.costume == nil) {
                        $0.choose(nil)
                    } picture: {
                        Knox(outfit: .none, isStill: true)
                    }
                    ForEach(Costume.allCases, id: \.self) { costume in
                        item(costume.name, level: costume.level, isOn: store.state.costume == costume) {
                            $0.choose(costume)
                        } picture: {
                            Knox(outfit: .only(costume), isStill: true)
                        }
                    }
                }
                Text("Behind the door").font(.label).padding(.top, 18)
                grid {
                    ForEach(Place.allCases, id: \.self) { place in
                        item(place.name, level: place.level, isOn: store.state.place == place) {
                            $0.choose(place)
                        } picture: {
                            Window(sunHeight: 1, place: place)
                        }
                    }
                }
                Text(visitors).foregroundStyle(Color.muted).padding(.top, 14)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 16)
        } bottom: {
            if let note {
                Text(note).foregroundStyle(Color.alert).frame(maxWidth: .infinity).accessibilityIdentifier("note")
            }
        }
        .sensoryFeedback(.selection, trigger: store.state.costume)
        .sensoryFeedback(.selection, trigger: store.state.place)
    }

    private func grid(@ViewBuilder _ items: () -> some View) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 22, content: items)
            .padding(.top, 20)
    }

    private func item(
        _ name: String, level: Int, isOn: Bool, choose: @escaping (inout CoachState) -> Void,
        @ViewBuilder picture: () -> some View
    ) -> some View {
        let has = level <= store.state.level
        return Button {
            note = has ? nil : "\(name) comes with level \(level)."
            if has { store.change(choose) }
        } label: {
            VStack(spacing: 3) {
                picture().opacity(has ? 1 : 0.5)
                Text(name).font(.small).lineLimit(1).minimumScaleFactor(0.7)
                Group {
                    if isOn {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.forest)
                    } else {
                        Text(has ? " " : "Level \(level)").foregroundStyle(Color.muted)
                    }
                }
                .font(.small)
                .frame(minHeight: 20)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(has ? name : "\(name), level \(level)")
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }

    private var visitors: String {
        let here = store.state.visitors.map(\.name)
        let next = here.count < Visitor.allCases.count ? "A perfect week brings \(here.isEmpty ? "a" : "another") visitor." : ""
        return here.isEmpty ? next : "In your sky: \(here.formatted()). \(next)"
    }
}
