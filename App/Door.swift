import CoachCore
import Foundation
import Observation
import UIKit

/// Opens and closes the way into the gated apps.
///
/// On its own, the app only starts the pass and opens the app. With Foqos it
/// first runs a shortcut that starts a break in Foqos, and continues when that
/// shortcut calls back.
@MainActor @Observable
final class Door {
    static let shared = Door()

    /// Shown to the person when something went wrong.
    var problem: String?
    /// True while Foqos is being asked to open. Saved, because iPhone may end
    /// our app while Shortcuts is in front.
    var isOpening: Bool { store.state.grant != nil }

    private let store = CoachStore.shared

    // MARK: Pass

    /// Starts a pass and opens the app.
    func open(_ app: GatedApp, minutes: Int, isEmergency: Bool = false) async {
        guard !isOpening else { return }
        if Variant.usesFoqos {
            store.change { $0.setGrant(app, minutes: minutes, isEmergency: isEmergency, now: Clock.now.date) }
            await unlock()
        } else {
            await start(app, minutes: minutes, isEmergency: isEmergency)
        }
    }

    private func start(_ app: GatedApp, minutes: Int, isEmergency: Bool) async {
        let pass = store.change {
            $0.startPass(for: app, minutes: minutes, isEmergency: isEmergency, now: Clock.now)
        }
        guard pass != nil else {
            problem = "No pass is possible right now."
            await lockIfNeeded()
            return
        }
        // Without a link the person opens the app by hand. The screen says so.
        guard let url = app.url, await !UIApplication.shared.open(url) else { return }
        store.change { $0.cancelPass(now: Clock.now.date) }
        problem = "\(app.name) could not be opened. Is it installed? Your pass was not used."
        await lockIfNeeded()
    }

    /// Goes back into the app during a pass.
    func reopen(_ pass: Pass) async {
        if Variant.usesFoqos {
            // Foqos may have locked by itself. Asking again does no harm.
            await unlock()
        } else {
            await openApp(of: pass)
        }
    }

    private func openApp(of pass: Pass) async {
        guard let url = store.state.app(of: pass)?.url, await !UIApplication.shared.open(url) else { return }
        problem = "\(pass.app) could not be opened."
    }

    func finish() async {
        store.change { $0.finishPass(now: Clock.now.date) }
        await lockIfNeeded()
    }

    // MARK: Foqos

    private static let unlockShortcut = "Time Coach Unlock"
    private static let lockShortcut = "Time Coach Lock"
    private var lastLockTry: Date?
    private var activations = 0

    var needsLock: Bool {
        guard store.state.isUnlocked, !isOpening else { return false }
        return !isPassRunning
    }

    private var isPassRunning: Bool {
        if case .running = store.state.gate(at: Clock.now) { true } else { false }
    }

    private func unlock() async {
        // Until Foqos says otherwise, the lock may be open.
        store.change { $0.setUnlocked(true, now: Clock.now.date) }
        await run(Self.unlockShortcut, thenCall: "unlocked")
    }

    /// Closes Foqos again when no pass is running.
    func lockIfNeeded() async {
        guard needsLock else { return }
        lastLockTry = .now
        await run(Self.lockShortcut, thenCall: "locked")
    }

    /// Our app came to the front.
    func cameToFront() async {
        activations += 1
        let activation = activations
        store.change { $0.cameToFront(now: Clock.now) }
        if isOpening {
            // The callback arrives within a moment. None means the person came back by hand.
            try? await Task.sleep(for: .seconds(2))
            guard activation == activations, UIApplication.shared.applicationState == .active else { return }
            if isOpening {
                store.change { _ = $0.takeGrant(now: Clock.now.date) }
                problem = "Foqos did not open. Check the shortcut \"\(Self.unlockShortcut)\", then try again."
            }
        }
        // Not again right after a try, or a broken shortcut would send the
        // person back and forth. The home screen shows a button for that.
        if let lastLockTry, abs(lastLockTry.timeIntervalSinceNow) < 60 { return }
        await lockIfNeeded()
    }

    /// The pass ended while our app is on screen. The guard gets a moment to lock first.
    func passEnded() async {
        try? await Task.sleep(for: .seconds(3))
        guard UIApplication.shared.applicationState == .active else { return }
        await lockIfNeeded()
    }

    /// A shortcut called back.
    func handle(_ url: URL) async {
        guard Variant.usesFoqos, url.scheme == Variant.urlScheme else { return }
        let message = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "errorMessage" }?.value
        switch url.host() {
        case "unlocked":
            if let grant = store.change({ $0.takeGrant(now: Clock.now.date) }) {
                await start(grant.app, minutes: grant.minutes, isEmergency: grant.isEmergency)
            } else if case .running(let pass) = store.state.gate(at: Clock.now) {
                await openApp(of: pass)
            } else {
                problem = "Opening Foqos took too long."
                await lockIfNeeded()
            }
        case "locked":
            store.change { $0.setUnlocked(false, now: Clock.now.date) }
        case "unlocked-failed":
            let isPassRunning = self.isPassRunning
            store.change {
                _ = $0.takeGrant(now: Clock.now.date)
                // With an error, Foqos did not open now. It may still be open
                // from before during a pass, and after a cancel we cannot know.
                if message != nil, !isPassRunning { $0.setUnlocked(false, now: Clock.now.date) }
                $0.note("Foqos did not open: \(message ?? "canceled")", now: Clock.now.date)
            }
            problem = "Foqos did not open. \(message ?? "")"
        case "locked-failed":
            store.note("Foqos did not lock: \(message ?? "canceled")")
            problem = "Foqos did not lock. \(message ?? "")"
        default:
            break
        }
    }

    private func run(_ shortcut: String, thenCall host: String) async {
        #if DEBUG
        if Switches["COACH_SCRIPT"] != nil, Switches["COACH_REAL_LOCK"] == nil {
            await handle(URL(string: "\(Variant.urlScheme)://\(host)")!)
            return
        }
        #endif
        var link = URLComponents()
        link.scheme = "shortcuts"
        link.host = "x-callback-url"
        link.path = "/run-shortcut"
        link.queryItems = [
            URLQueryItem(name: "name", value: shortcut),
            URLQueryItem(name: "x-success", value: "\(Variant.urlScheme)://\(host)"),
            URLQueryItem(name: "x-cancel", value: "\(Variant.urlScheme)://\(host)-failed"),
            URLQueryItem(name: "x-error", value: "\(Variant.urlScheme)://\(host)-failed"),
        ]
        guard let url = link.url, await UIApplication.shared.open(url) else {
            let isPassRunning = self.isPassRunning
            store.change {
                _ = $0.takeGrant(now: Clock.now.date)
                if host == "unlocked", !isPassRunning { $0.setUnlocked(false, now: Clock.now.date) }
            }
            problem = "The Shortcuts app could not be opened."
            return
        }
    }
}
