import SwiftUI

@main
struct CoachApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ProbeScreen()
                .preferredColorScheme(.light)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { ProbeStore.shared.cameToFront() }
        }
    }
}
