import CoachCore
import Foundation
import Observation

/// The one place that holds and saves the state. The screen and both
/// automations run in the same process and share it.
@MainActor @Observable
final class ProbeStore {
    static let shared = ProbeStore(file: .documentsDirectory.appending(path: "probe.json"))

    private(set) var state: ProbeState
    /// Set when saving or loading failed, so a problem is never silent.
    private(set) var storageProblem: String?

    private let file: URL
    /// False when there is a file we could not read. Saving would destroy it.
    private var maySave = true

    init(file: URL) {
        self.file = file
        state = ProbeState(now: .now)
        guard FileManager.default.fileExists(atPath: file.path) else {
            save()
            return
        }
        do {
            state = try JSONDecoder().decode(ProbeState.self, from: Data(contentsOf: file))
        } catch {
            maySave = false
            storageProblem = "Saved data could not be read: \(error.localizedDescription)"
        }
    }

    func appOpened(_ app: String?, via route: String) -> Bool {
        change { $0.appOpened(app, via: route, now: .now) }
    }

    func appClosed(_ app: String?) {
        change { _ = $0.appClosed(app, now: .now) }
    }

    func cameToFront() {
        change { $0.cameToFront(now: .now) }
    }

    func startPass(minutes: Int) {
        change { $0.startPass(minutes: minutes, now: .now) }
    }

    func endPass() {
        change { $0.endPass(now: .now) }
    }

    func note(_ text: String) {
        change { $0.note(text, now: .now) }
    }

    func resetCounts() {
        change { $0.resetCounts(now: .now) }
    }

    private func change<Result>(_ update: (inout ProbeState) -> Result) -> Result {
        let before = state
        let result = update(&state)
        if state != before { save() }
        return result
    }

    private func save() {
        guard maySave else { return }
        do {
            try JSONEncoder().encode(state).write(to: file, options: .atomic)
            storageProblem = nil
        } catch {
            storageProblem = "Saving failed: \(error.localizedDescription)"
        }
    }
}
