import SwiftUI

@main
struct CoachApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootScreen()
                .onOpenURL { url in Task { await Door.shared.handle(url) } }
                .task { await Refresh.remind() }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { Task { await Door.shared.cameToFront() } }
        }
    }
}
