import CoachCore
import SwiftUI

/// A number of coins.
struct Coins: View {
    let amount: Int
    var size = 20.0

    var body: some View {
        HStack(spacing: 5) {
            Picture(pieces: Treasure.coin).frame(width: size, height: size)
            Text("\(amount)").contentTransition(.numericText())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count(amount, "coin"))
    }
}

/// How rare a costume is.
private struct RankLabel: View {
    let rank: Rank

    var body: some View {
        Text(rank.name)
            .font(.custom("Outfit-SemiBold", size: 15, relativeTo: .footnote))
            .foregroundStyle(.white)
            .padding(.horizontal, 13)
            .padding(.vertical, 4)
            .background(rank.color, in: .capsule)
    }
}

/// Costumes to buy and to wear, the places behind the door, and the titles.
struct WardrobeScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @State private var note: String?
    /// Shown large over everything, so the list stays where it is.
    @State private var shown: Costume?

    var body: some View {
        ZStack {
            list.accessibilityHidden(shown != nil)
            if let shown {
                CostumeScreen(costume: shown, go: go) { self.shown = nil }.transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: shown)
    }

    private var list: some View {
        Page {
            Button("Back") { go(.path) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
            Coins(amount: store.state.coins).font(.label).padding(.trailing, 10)
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Wardrobe").font(.heading).accessibilityAddTraits(.isHeader).accessibilityIdentifier("title")
                Text("\(store.state.costumes.count) of \(Costume.allCases.count) costumes")
                    .font(.lead)
                    .foregroundStyle(Color.muted)
                    .accessibilityIdentifier("detail")
                ForEach(Rank.allCases, id: \.self) { rank in costumes(rank) }
                Text("Behind the door").font(.label).padding(.top, 22)
                grid { ForEach(Place.allCases, id: \.self) { place in item(place) } }
                titles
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
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 26, content: items)
            .padding(.top, 24)
    }

    @ViewBuilder
    private func costumes(_ rank: Rank) -> some View {
        let isOpen = store.state.has(rank)
        HStack(spacing: 10) {
            RankLabel(rank: rank)
            if !isOpen { Text("From level \(rank.level)").font(.small).foregroundStyle(Color.muted) }
        }
        .padding(.top, 22)
        grid {
            if rank == .common {
                item("Just \(store.state.settings.keeperName)", isOn: store.state.costume == nil) {
                    note = nil
                    store.change { $0.choose(nil) }
                } picture: {
                    Knox(outfit: .none, isStill: true)
                } price: {
                    Text(" ")
                }
            }
            ForEach(rank.costumes, id: \.self) { costume in
                let has = store.state.has(costume)
                item(costume.name, isOn: store.state.costume == costume, isFaded: !has) {
                    note = nil
                    shown = costume
                } picture: {
                    Knox(outfit: .only(costume), isStill: true)
                } price: {
                    if has {
                        Text(" ")
                    } else if isOpen {
                        Coins(amount: rank.price, size: 15)
                    } else {
                        Text("Level \(rank.level)")
                    }
                }
            }
        }
    }

    private func item(_ place: Place) -> some View {
        let has = store.state.has(place)
        return item(place.name, isOn: store.state.place == place, isFaded: !has) {
            note = has ? nil : "\(place.name) comes with level \(place.level)."
            store.change { $0.choose(place) }
        } picture: {
            Window(sunHeight: 1, place: place)
        } price: {
            Text(has ? " " : "Level \(place.level)")
        }
    }

    private func item(
        _ name: String, isOn: Bool, isFaded: Bool = false, choose: @escaping () -> Void,
        @ViewBuilder picture: () -> some View, @ViewBuilder price: () -> some View
    ) -> some View {
        Button(action: choose) {
            VStack(spacing: 3) {
                picture().opacity(isFaded ? 0.5 : 1)
                Text(name).font(.small).lineLimit(1).minimumScaleFactor(0.7)
                Group {
                    if isOn {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.forest)
                    } else {
                        price().foregroundStyle(Color.muted)
                    }
                }
                .font(.small)
                .frame(minHeight: 20)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(isFaded ? "Not yours yet" : "")
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Titles").font(.label).padding(.top, 22)
            ForEach(Honor.allCases, id: \.self) { title in
                let has = store.state.has(title)
                HStack {
                    TitleBadge(title: title, isStill: !has).opacity(has ? 1 : 0.45)
                    Spacer()
                    Text("Level \(title.level)").font(.small).foregroundStyle(Color.muted)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var visitors: String {
        let here = store.state.visitors.map(\.name)
        let next = here.count < Visitor.allCases.count ? "A perfect week brings \(here.isEmpty ? "a" : "another") visitor." : ""
        return here.isEmpty ? next : "In your sky: \(here.formatted()). \(next)"
    }
}

/// One costume, large, with what it takes to get it.
private struct CostumeScreen: View {
    let costume: Costume
    let go: (RootScreen.Place) -> Void
    let close: () -> Void

    private let store = CoachStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isNew = false

    var body: some View {
        let has = store.state.has(costume)
        Page {
            Button("Back", action: close).buttonStyle(LinkButton(color: .ink))
            Spacer()
            Coins(amount: store.state.coins).font(.label).padding(.trailing, 10)
        } content: {
            VStack(spacing: 8) {
                Spacer(minLength: 40)
                ZStack {
                    Knox(mood: isNew ? .yes : .listening, outfit: .only(costume))
                    if isNew, !reduceMotion { Burst() }
                }
                .frame(maxHeight: 290)
                .accessibilityHidden(true)
                Spacer(minLength: 8)
                RankLabel(rank: costume.rank)
                Text(costume.name).font(.heading).accessibilityAddTraits(.isHeader).accessibilityIdentifier("title")
                Text(has ? "It is yours." : offer).font(.lead).foregroundStyle(Color.muted).accessibilityIdentifier("detail")
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        } bottom: {
            if has {
                Button("Show it to a friend") {
                    store.change { $0.choose(costume) }
                    go(.card)
                }
                .buttonStyle(BigButton())
                if store.state.costume != costume {
                    Button("Wear it") { store.change { $0.choose(costume) } }.buttonStyle(BigButton(kind: .soft))
                }
            } else {
                Button(action: buy) {
                    HStack(spacing: 8) {
                        Text("Buy for")
                        Coins(amount: costume.rank.price)
                    }
                }
                .buttonStyle(BigButton())
                .disabled(!store.state.canBuy(costume))
                .accessibilityLabel("Buy for \(costume.rank.price) coins")
            }
        }
        .sensoryFeedback(.success, trigger: isNew)
    }

    private var offer: String {
        let rank = costume.rank, missing = rank.price - store.state.coins
        if !store.state.has(rank) { return "\(rank.name) costumes open at level \(rank.level)." }
        return missing > 0 ? "\(count(missing, "coin")) to go. A good week brings you closer." : "You have enough for it."
    }

    private func buy() {
        store.change { $0.buy(costume, now: Clock.now.date) }
        guard store.state.has(costume) else { return }
        isNew = true
        Sounds.play(.key)
    }
}

/// What a friend gets to see.
private struct FriendCard: View {
    static let size = CGSize(width: 320, height: 545)

    let state: CoachState

    var body: some View {
        VStack(spacing: 8) {
            Text(state.settings.userName.isEmpty ? state.settings.keeperName : state.settings.userName).font(Self.big)
            if let title = state.title { TitleBadge(title: title, isStill: true) }
            Knox(mood: .yes, outfit: state.costume.map { Knox.Outfit.only($0) } ?? Knox.Outfit.none, isStill: true)
                .frame(height: 210)
                .padding(.top, 58)
                .padding(.bottom, 6)
            if let costume = state.costume {
                Text(costume.name).font(Self.big)
                Text("\(costume.rank.name) costume").font(Self.small)
            }
            Spacer(minLength: 0)
            Rectangle().fill(.white.opacity(0.3)).frame(height: 1)
            HStack {
                fact("\(state.level)", "Level")
                fact("\(state.experience)", "XP")
                fact("\(state.costumes.count) of \(Costume.allCases.count)", "Costumes")
            }
        }
        .foregroundStyle(.white)
        .padding(22)
        .frame(width: Self.size.width, height: Self.size.height)
        .background {
            LinearGradient(
                colors: [state.costume?.rank.color ?? .forest, .nightSky], startPoint: .top, endPoint: .init(x: 0.6, y: 1.3)
            )
        }
        .clipShape(.rect(cornerRadius: 32))
        .dynamicTypeSize(.large)
    }

    private static let big = Font.custom("Outfit-SemiBold", fixedSize: 25)
    private static let small = Font.custom("Outfit-Regular", fixedSize: 15)

    private func fact(_ value: String, _ name: String) -> some View {
        VStack(spacing: 1) {
            Text(value).font(.custom("Outfit-SemiBold", fixedSize: 20))
            Text(name).font(Self.small).opacity(0.9)
        }
        .frame(maxWidth: .infinity)
    }
}

/// The card, and a way to send it as a picture.
struct CardScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @State private var picture: Image?

    var body: some View {
        Page {
            Button("Back") { go(.path) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
        } content: {
            FriendCard(state: store.state)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(message)
                .accessibilityIdentifier("card")
                .padding(.vertical, 12)
        } bottom: {
            if let picture {
                ShareLink(item: picture, message: Text(message), preview: SharePreview("Knock", image: picture)) {
                    Text("Send to a friend")
                }
                .buttonStyle(BigButton())
            }
        }
        .task {
            let renderer = ImageRenderer(content: FriendCard(state: store.state))
            renderer.scale = 3
            picture = renderer.uiImage.map { Image(uiImage: $0) }
        }
    }

    private var message: String {
        let state = store.state
        let level = state.title.map { "\($0.name), level" } ?? "Level"
        let costume = state.costume.map {
            "\(state.settings.keeperName) wears the \($0.rank.name.lowercased()) \($0.name). "
        } ?? ""
        return "\(level) \(state.level), \(state.experience) XP in Knock. \(costume)Which level are you?"
    }
}
