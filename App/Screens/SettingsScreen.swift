import CoachCore
import SwiftUI

struct SettingsScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    private let door = Door.shared

    var body: some View {
        let state = store.state
        let settings = state.settings
        Page {
            Button("Back") { go(.home) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
            Button("Check-up") { go(.checkUp) }.buttonStyle(LinkButton())
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                Text("Settings")
                    .font(.heading)
                    .padding(.horizontal, 6)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                HStack(spacing: 16) {
                    Knox(tint: .sand, eyes: .forest, pupils: .sand).frame(width: 66, height: 77)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(settings.keeperName).font(.number(20)).foregroundStyle(Color.sand)
                        Text("looks after \(count(state.apps.count, "app"))\(settings.userName.isEmpty ? "" : " for \(settings.userName)")")
                            .foregroundStyle(Color.soft)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .background(Color.forest, in: .rect(cornerRadius: 26))
                Card {
                    SettingRow(title: "Your name", value: settings.userName.isEmpty ? "Add it" : settings.userName) { go(.edit(.names)) }
                    SettingRow(title: "Gatekeeper", value: settings.keeperName) { go(.edit(.names)) }
                    SettingRow(title: "Knock", value: settings.neededKnock == nil ? "Not learned" : "Learned") { go(.edit(.knock)) }
                }
                Card {
                    SettingRow(title: "Apps", value: state.apps.isEmpty ? "None" : state.apps.map(\.name).formatted()) { go(.edit(.apps)) }
                    SettingRow(
                        title: "Free time", note: settings.nextFreeMinutes.map { "\(hours($0)) from tomorrow" },
                        value: hours(settings.freeMinutes) + " a day"
                    ) { go(.edit(.time)) }
                    SettingRow(
                        title: "Bedtime", note: settings.nextNight == nil ? nil : "From tomorrow",
                        value: (settings.nextNight ?? settings.night).text
                    ) { go(.edit(.night)) }
                }
                Card {
                    Toggle(isOn: Binding { settings.hasSounds } set: { on in
                        store.change { $0.setSounds(on) }
                        Sounds.prepare()
                        Sounds.play(.knock)
                    }) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Sounds")
                            Text("Off in silent mode too").font(.small).foregroundStyle(Color.muted)
                        }
                    }
                    .tint(.forest)
                    .frame(minHeight: 54)
                    SettingRow(title: "Alarm", value: door.signal == .alarm ? "On" : "Off") { go(.edit(.alarm)) }
                    SettingRow(title: "Door", value: state.doorProblem == nil ? "Working" : "Needs a look") { go(.edit(.door)) }
                }
                VStack(spacing: 10) {
                    HStack(alignment: .top) {
                        fixed(Rules.passesPerDay, "passes after that")
                        fixed(Rules.longestPass, "minutes at most")
                        fixed(Rules.waitBetweenPasses, "minutes between")
                        fixed(Rules.emergencyMinutes, "in an emergency")
                    }
                    Text("These never change.").font(.small).foregroundStyle(Color.muted)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 14)
                .background(Color.field, in: .rect(cornerRadius: 24))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        } bottom: {}
    }

    private func fixed(_ number: Int, _ text: String) -> some View {
        VStack(spacing: 2) {
            Text("\(number)").font(.number(25)).foregroundStyle(Color.forest)
            Text(text).font(.custom("Outfit-Regular", size: 13, relativeTo: .footnote)).foregroundStyle(Color.muted)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
