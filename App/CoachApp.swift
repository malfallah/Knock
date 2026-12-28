import SwiftUI

@main
struct CoachApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootScreen()
                .task { await Refresh.remind() }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            CoachStore.shared.change { $0.cameToFront(now: Clock.now) }
            Sounds.prepare()
            // Alarms may have been switched off in the iPhone settings.
            Task { await Door.shared.checkSignal() }
        }
    }
}
