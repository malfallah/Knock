import CoachCore
import SwiftUI

/// The tree that grows now.
struct TreeScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isGrown = false

    var body: some View {
        if let tree = store.state.tree {
            Page {
                Button("Back") { go(.home) }.buttonStyle(LinkButton(color: .ink))
                Spacer()
                Button("Grove") { go(.grove) }
            } content: {
                VStack(alignment: .leading, spacing: 8) {
                    Landscape {
                        TreeDrawing(growth: isGrown ? tree.growth : 0, showsGhosts: true)
                    }
                    .accessibilityElement()
                    .accessibilityLabel("Your tree, \(tree.kept) of \(tree.goal) days grown")
                    .padding(.bottom, 18)
                    Group {
                        Text("\(tree.kept) of \(tree.goal) days kept")
                            .font(.heading)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("title")
                        Text(message(tree))
                            .font(.lead)
                            .foregroundStyle(Color.muted)
                    }
                    .padding(.horizontal, 28)
                    Spacer(minLength: 0)
                }
            } bottom: {
                Text("Missed a day? Your tree waits. It never dies.")
                    .foregroundStyle(Color.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(LinkButton())
            .onAppear { withAnimation(reduceMotion ? nil : .smooth(duration: 1.6)) { isGrown = true } }
        } else {
            PlantScreen(go: go)
        }
    }

    private func message(_ tree: Tree) -> String {
        guard store.state.isTodayKept else { return "Today does not count. Tomorrow is a new day." }
        return tree.goal == TreeDrawing.clusters.count
            ? "Keep your limits today and the next branch grows tonight."
            : "Keep your limits today and your tree grows tonight."
    }
}

/// Every finished tree, in bright colors.
struct GroveScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isNew = false
    @State private var isGrown = false

    var body: some View {
        let grove = store.state.grove
        Page {
            Button("Back") { leave(to: store.state.tree == nil ? .home : .tree) }
                .buttonStyle(LinkButton(color: .ink))
            Spacer()
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                Landscape {
                    let shown = Array(grove.suffix(Self.most))
                    let spots = Self.spots(shown.count)
                    ForEach(Array(shown.enumerated()), id: \.element.id) { i, tree in
                        let isLast = i == shown.count - 1
                        TreeDrawing(
                            growth: isLast && isNew && !isGrown ? 0 : 1, leaves: .finished(goal: tree.goal)
                        )
                        .scaleEffect(spots[i].scale, anchor: .topLeading)
                        .offset(x: spots[i].x - 173 * spots[i].scale, y: spots[i].y - 378 * spots[i].scale)
                    }
                    if isNew, !reduceMotion, let last = spots.last {
                        Burst().position(x: last.x, y: last.y - 100)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel(count(grove.count, "grown tree"))
                .padding(.bottom, 18)
                Group {
                    Text(isNew ? "Your tree is grown" : grove.isEmpty ? "No trees yet" : count(grove.count, "tree") + " grown")
                        .font(.heading)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("title")
                    Text(
                        isNew ? "You kept your limits for \(grove.last?.goal ?? 0) days. It stays here."
                            : "Every finished challenge stays here."
                    )
                    .font(.lead)
                    .foregroundStyle(Color.muted)
                }
                .padding(.horizontal, 28)
                Spacer(minLength: 0)
            }
        } bottom: {
            if store.state.tree == nil {
                Button("Plant the next one") { leave(to: .plant) }.buttonStyle(BigButton(kind: .soft))
            }
        }
        .onAppear {
            isNew = store.state.celebrated < grove.count
            withAnimation(reduceMotion ? nil : .smooth(duration: 1.6)) { isGrown = true }
        }
        .sensoryFeedback(.success, trigger: isNew)
    }

    private func leave(to place: RootScreen.Place) {
        store.change { $0.celebrate() }
        go(place)
    }

    private static let most = 15

    /// Where the trees stand: three large ones as in the design, or rows of small ones.
    private static func spots(_ number: Int) -> [(x: Double, y: Double, scale: Double)] {
        if number == 1 { return [(173, 346, 0.6)] }
        if number <= 3 { return Array([(70, 350, 0.46), (176, 326, 0.42), (282, 352, 0.46)].prefix(number)) }
        return (0..<number).map { i in
            let row = i / 5
            return (40 + Double(i % 5) * 66 + (row == 1 ? 12 : 0), 312 + Double(row) * 34, 0.24 + Double(row) * 0.03)
        }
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
                let distance = 60 + Double(i * 37 % 110)
                Circle()
                    .fill(Self.colors[i % Self.colors.count])
                    .frame(width: 6 + Double(i % 4) * 3)
                    .offset(x: isOut ? cos(angle) * distance : 0, y: isOut ? sin(angle) * distance : 0)
                    .opacity(isOut ? 0 : 1)
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 2).delay(0.8)) { isOut = true } }
        .allowsHitTesting(false)
    }
}

/// Chooses the length of the next challenge.
struct PlantScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @State private var goal = Rules.challenges[0]

    var body: some View {
        Page {
            Button("Back") { go(.home) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
            if !store.state.grove.isEmpty { Button("Grove") { go(.grove) }.buttonStyle(LinkButton()) }
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                Spacer(minLength: 0)
                Sprout()
                Spacer(minLength: 0)
                Text("Plant a tree")
                    .font(.heading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                Text("It grows on every day you keep your limits. Longer challenges grow rarer trees.")
                    .font(.lead)
                    .foregroundStyle(Color.muted)
                HStack(spacing: 10) {
                    ForEach(Rules.challenges, id: \.self) { days in
                        Button { goal = days } label: {
                            VStack(spacing: 2) {
                                Text("\(days)").font(.number(26))
                                Text("days").font(.small)
                            }
                            .frame(maxWidth: .infinity, minHeight: 84)
                            .foregroundStyle(goal == days ? .white : Color.ink)
                            .background(goal == days ? Color.forest : .field, in: .rect(cornerRadius: 24))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(days) days")
                        .accessibilityAddTraits(goal == days ? .isSelected : [])
                    }
                }
                .padding(.top, 14)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        } bottom: {
            Button("Plant it") {
                store.change { $0.plant(goal: goal, now: Clock.now) }
                go(.tree)
            }
            .buttonStyle(BigButton())
        }
        .sensoryFeedback(.selection, trigger: goal)
    }
}
