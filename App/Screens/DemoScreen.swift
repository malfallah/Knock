#if TESTVERSION
import CoachCore
import SwiftUI

/// Jumps to any situation. Only in test versions: the official one is built without it.
struct DemoScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @State private var chat = ChatTest()

    var body: some View {
        Page {
            Button("Back") { go(.home) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                Text("Demo controls")
                    .font(.heading)
                    .padding(.horizontal, 6)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                Text(store.isDemo
                    ? "This is a demo. Your real progress is safe, and nothing here counts."
                    : "Your real progress is put aside until you go back to it.")
                    .foregroundStyle(Color.muted)
                    .padding(.horizontal, 6)
                    .accessibilityIdentifier("detail")
                Text("AI chat").font(.label).padding(.horizontal, 6).padding(.top, 8)
                Button(chat.isRunning ? "Knox is chatting…" : "Test the AI chat") { Task { await chat.run() } }
                    .buttonStyle(BigButton(kind: .soft))
                    .disabled(chat.isRunning)
                if !chat.lines.isEmpty {
                    ForEach(Array(chat.lines.enumerated()), id: \.offset) { _, line in
                        Text(line).font(.small).foregroundStyle(line.hasPrefix("Knox:") ? Color.ink : .muted)
                    }
                    if !chat.isRunning {
                        ShareLink("Share this chat", item: chat.lines.joined(separator: "\n")).buttonStyle(BigButton(kind: .soft))
                    }
                }
                group("Time", [.free, .lastMinute, .bedtime])
                group("At the door", [.used, .sameReason, .waiting, .noPasses])
                group("Challenge", [.challenge, .challengeLimit, .perfectWeek])
                group("Levels", [.level5, .level10, .level20, .level30, .level40])
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 12)
        } bottom: {
            if store.isDemo {
                Button("Back to my real progress") {
                    store.endDemo()
                    go(.home)
                }
                .buttonStyle(BigButton())
            }
        }
    }

    private func group(_ name: String, _ scenes: [DemoScene]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(name).font(.label).padding(.horizontal, 6).padding(.top, 8)
            ForEach(scenes, id: \.self) { scene in
                Button {
                    store.startDemo(scene)
                    go(scene.level == nil ? .home : .path)
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(scene.name).font(.label)
                        Text(scene.hint).font(.small).foregroundStyle(Color.muted).multilineTextAlignment(.leading)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
                    .background(Color.field, in: .rect(cornerRadius: 22))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(scene.name)
                .accessibilityHint(scene.hint)
            }
        }
    }
}

/// Leads to the demo controls from the first screen.
struct DemoButton: View {
    let go: (RootScreen.Place) -> Void

    var body: some View {
        if isShown {
            Button(CoachStore.shared.isDemo ? "Demo is on" : "Demo") { go(.demo) }.accessibilityIdentifier("demo")
        }
    }

    /// Not in the pictures of the walkthrough.
    private var isShown: Bool {
        #if DEBUG
        Switches["COACH_DEMO"] != nil
        #else
        true
        #endif
    }
}

private extension DemoScene {
    var name: String {
        switch self {
        case .free: "Free time"
        case .lastMinute: "Time is up in 90 seconds"
        case .used: "Free time used up"
        case .sameReason: "Same reason again"
        case .waiting: "Just had a pass"
        case .noPasses: "No passes left"
        case .bedtime: "Bedtime"
        case .challenge: "In a challenge"
        case .challengeLimit: "Challenge limit in 90 seconds"
        case .perfectWeek: "A perfect week"
        case .level5, .level10, .level20, .level30, .level40: "Level \(level ?? 1)"
        }
    }

    var hint: String {
        switch self {
        case .free: "All of it is left."
        case .lastMinute: "Open one of your apps, stay in it, and see if Knock comes."
        case .used: "Knock and talk. \"First time today\" is a lie now."
        case .sameReason: "You had a pass to reply to Lina about dinner. Ask for it again."
        case .waiting: "The door rests before the next pass."
        case .noPasses: "Three were used today."
        case .bedtime: "The door is closed for the night."
        case .challenge: "Three good days, and no app is allowed now. Open one."
        case .challengeLimit: "Open one of your apps, stay in it, and see if Knock comes."
        case .perfectWeek: "Seven good days, and what they bring."
        case .level5: "The first key, and an offer of less time."
        case .level10: "The bronze title and rare costumes."
        case .level20: "The silver title and epic costumes."
        case .level30: "The gold title, Mars and legendary costumes."
        case .level40: "The end of the path, with coins for every costume."
        }
    }
}
#endif
