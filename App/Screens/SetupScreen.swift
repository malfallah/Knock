import CoachCore
import SwiftUI

/// What the person has to do once, because iPhone does not let an app do it.
struct SetupScreen: View {
    @Binding var didSetUp: Bool
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        Page {
            if didSetUp { Button("Back") { go(.rules) }.buttonStyle(LinkButton(color: .ink)) }
            Spacer()
            Button("Check-up") { go(.checkUp) }.buttonStyle(LinkButton())
        } content: {
            VStack(alignment: .leading, spacing: 26) {
                Text("Set up once")
                    .font(.heading)
                    .padding(.top, 12)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                ForEach(Array(steps.enumerated()), id: \.offset) { i, step in view(step, number: i + 1) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
        } bottom: {
            Button("Done") {
                didSetUp = true
                go(.home)
            }
            .buttonStyle(BigButton())
        }
    }

    private struct Step {
        let title: String
        var lines: [String] = []
        var button: (title: String, action: () -> Void)?
        /// Nil when the app cannot tell.
        var isDone: Bool?
    }

    private func view(_ step: Step, number: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Group {
                if step.isDone == true {
                    Image(systemName: "checkmark").font(.title3.weight(.bold)).accessibilityLabel("Done")
                } else {
                    Text("\(number)").font(.number(26))
                }
            }
            .foregroundStyle(Color.forest)
            .frame(width: 30, alignment: .leading)
            VStack(alignment: .leading, spacing: 8) {
                Text(step.title).font(.button)
                ForEach(step.lines, id: \.self) { Text($0).foregroundStyle(Color.muted) }
                if let button = step.button {
                    Button(button.title, action: button.action)
                        .buttonStyle(LinkButton(color: .forest))
                        .fontWeight(.semibold)
                        .padding(.leading, -10)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var steps: [Step] {
        let shortcuts = ("Open Shortcuts", { open("shortcuts://") })
        var steps = [
            Step(title: "Choose your apps", button: ("Choose apps", { go(.apps) })),
            Step(
                title: "Allow alarms and notifications",
                lines: ["The alarm rings when your time is up."],
                button: ("Allow", { Task { await EndSignal.askPermission(); await Refresh.remind() } })
            ),
        ]
        if Variant.usesFoqos {
            steps.append(Step(
                title: "Make a profile in Foqos",
                lines: [
                    "Install Foqos from the App Store, allow Screen Time, and add a profile with the same apps. Choose Manual.",
                    "Schedule: every day, 6:30 AM to 6:25 AM.",
                    "Allow Timed Breaks: on, 50 minutes. Allow Multiple Breaks: on.",
                    "Prevent App Deletion: on. Prevent New App Installs: off, or this app cannot be refreshed.",
                    "Start the profile by hand today. From tomorrow it starts by itself.",
                ],
                button: ("Get Foqos", { open("https://apps.apple.com/app/id6736793117") })
            ))
            steps.append(Step(
                title: "Make two shortcuts",
                lines: [
                    "Time Coach Unlock, with one action: Start Foqos Break.",
                    "Time Coach Lock, with one action: End Foqos Break.",
                    "The names must be exactly like this. Turn off Show When Run in both actions, if you see it.",
                ],
                button: shortcuts
            ))
        }
        steps.append(Step(
            title: "Automation: app is opened",
            lines: [
                "In Shortcuts, tap Automation, then the plus, then App. Choose your apps, Is Opened and Run Immediately.",
                Variant.usesFoqos
                    ? "Add these actions in this order: Check the Gate, Guard Until the Pass Ends, End Foqos Break, Confirm the Lock. Turn off Show When Run in End Foqos Break, if you see it."
                    : "Add these actions in this order: Check the Gate, Guard Until the Pass Ends.",
                "Set App to Shortcut Input in the actions that have it.",
            ],
            button: shortcuts, isDone: store.state.hasSeenOpening
        ))
        steps.append(Step(
            title: "Automation: app is closed",
            lines: [
                "The same apps, but Is Closed and Run Immediately.",
                "Add one action: Record Leaving. Set App to Shortcut Input.",
            ],
            button: shortcuts, isDone: store.state.hasSeenClosing
        ))
        return steps
    }

    private func open(_ link: String) {
        if let url = URL(string: link) { openURL(url) }
    }
}
