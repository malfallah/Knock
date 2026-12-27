import CoachCore
import SwiftUI

/// The rules, to read and not to change.
struct RulesScreen: View {
    let go: (RootScreen.Place) -> Void

    var body: some View {
        Page {
            Button("Back") { go(.home) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
        } content: {
            VStack(alignment: .leading, spacing: 22) {
                Text("The rules")
                    .font(.heading)
                    .padding(.vertical, 12)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                rule(Rules.minutesPerDay, "minutes a day")
                rule(Rules.passesPerDay, "passes a day")
                rule(Rules.longestPass, "minutes at most per pass")
                rule(Rules.waitBetweenPasses, "minutes between passes")
                Divider().padding(.top, 6)
                VStack(alignment: .leading, spacing: 2) {
                    row("Bedtime", "10:30 PM to 6:30 AM")
                    link("Your apps", .apps)
                    link("Setup", .setup)
                }
                .font(.lead)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
        } bottom: {
            Text("Same rules every day. Nothing to adjust, nothing to argue with.")
                .font(.lead)
                .foregroundStyle(Color.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func rule(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text("\(number)").font(.number(46)).foregroundStyle(Color.forest).frame(minWidth: 64, alignment: .leading)
            Text(text).font(.lead)
        }
        .accessibilityElement(children: .combine)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(Color.muted)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private func link(_ title: String, _ place: RootScreen.Place) -> some View {
        Button { go(place) } label: {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Color.muted).accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
