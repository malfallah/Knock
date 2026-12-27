import CoachCore
import Foundation
import Observation
import UIKit

/// The way into the gated apps.
@MainActor @Observable
final class Door {
    static let shared = Door()

    /// Shown to the person when something went wrong.
    var problem: String?
    /// Nil until iPhone has answered.
    private(set) var signal: EndSignal.State?

    func checkSignal() async { signal = await EndSignal.state() }

    private let store = CoachStore.shared

    /// Starts a pass and opens the app.
    func open(_ app: GatedApp, minutes: Int, isEmergency: Bool = false) {
        let pass = store.change {
            $0.startPass(for: app, minutes: minutes, isEmergency: isEmergency, now: Clock.now)
        }
        guard pass != nil else {
            problem = "No pass is possible right now."
            return
        }
        // Without a link the person opens the app by hand. The screen says so.
        guard let url = app.url else { return }
        Task {
            guard await !UIApplication.shared.open(url) else { return }
            store.change { $0.cancelPass(now: Clock.now.date) }
            problem = "\(app.name) could not be opened. Is it installed? Your pass was not used."
        }
    }

    /// Opens an app without a pass: during a pass, or to try the door.
    func show(_ app: GatedApp) async {
        guard let url = app.url, await !UIApplication.shared.open(url) else { return }
        problem = "\(app.name) could not be opened. Is it installed?"
    }
}
