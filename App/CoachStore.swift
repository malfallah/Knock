import CoachCore
import Foundation
import Observation

/// The one place that holds and saves the state. The screens and the
/// automations run in the same process and share it.
@MainActor @Observable
final class CoachStore {
    static let shared = CoachStore(file: .documentsDirectory.appending(path: "coach.json"))

    private(set) var state: CoachState
    /// Set when saving or loading failed, so a problem is never silent.
    private(set) var storageProblem: String?

    private let file: URL
    /// False while there is a file we could not read. Saving would destroy it.
    private var maySave = true

    init(file: URL) {
        self.file = file
        state = CoachState(now: Clock.now)
        #if DEBUG
        if Switches["COACH_RESET"] != nil {
            try? FileManager.default.removeItem(at: file)
            UserDefaults.standard.removeObject(forKey: SetupStep.key)
        }
        if let ready = Switches.ready(Clock.now) {
            state = ready
            save()
            return
        }
        if let sample = Switches.sample(Clock.now) {
            state = sample
            save()
            return
        }
        #endif
        guard FileManager.default.fileExists(atPath: file.path) else {
            save()
            return
        }
        do {
            let data = try Data(contentsOf: file)
            if let saved = try? JSONDecoder().decode(CoachState.self, from: data) {
                state = saved
            } else if let old = CoachState(firstVersion: data, now: Clock.now) {
                state = old
                save()
            } else {
                try setAsideDamagedFile()
            }
        } catch {
            maySave = false
            storageProblem = "Saved data could not be read: \(error.localizedDescription)"
        }
    }

    /// Every change goes through here: it is saved, and the signal at the end
    /// of the pass is kept up to date.
    @discardableResult
    func change<Result>(_ update: (inout CoachState) -> Result) -> Result {
        let before = state
        var changed = state
        let result = update(&changed)
        if changed != before {
            state = changed
            save()
        }
        EndSignal.shared.update(to: state.signalTime(now: Clock.now.date))
        return result
    }

    func note(_ text: String) {
        change { $0.note(text, now: Clock.now.date) }
    }

    /// Keeps the damaged file for a look later, and starts again.
    private func setAsideDamagedFile() throws {
        let copy = file.deletingPathExtension().appendingPathExtension("damaged.json")
        try? FileManager.default.removeItem(at: copy)
        try FileManager.default.moveItem(at: file, to: copy)
        state.note("Saved data was damaged. Started again with new data", now: Clock.now.date)
        save()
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
