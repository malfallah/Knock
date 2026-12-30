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
    /// The real progress, while a demo is on.
    private let realFile: URL
    /// False while there is a file we could not read. Saving would destroy it.
    private var maySave = true

    init(file: URL) {
        self.file = file
        realFile = file.deletingLastPathComponent().appending(path: "coach-real.json")
        state = CoachState(now: Clock.now)
        #if !TESTVERSION
        // A demo of a test version was still on. This app has none, so it is over.
        bringBackRealFile()
        #endif
        #if DEBUG
        if Switches["COACH_RESET"] != nil {
            try? FileManager.default.removeItem(at: file)
            try? FileManager.default.removeItem(at: realFile)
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
        isDemo = FileManager.default.fileExists(atPath: realFile.path)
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
        EndSignal.shared.update(to: state.signal(now: Clock.now.date))
        return result
    }

    func note(_ text: String) {
        change { $0.note(text, now: Clock.now.date) }
    }

    // MARK: Demo

    /// Whether what is shown is only a demo.
    private(set) var isDemo = false

    @discardableResult
    private func bringBackRealFile() -> Bool {
        guard let real = try? Data(contentsOf: realFile), (try? JSONDecoder().decode(CoachState.self, from: real)) != nil,
            (try? real.write(to: file, options: .atomic)) != nil else { return false }
        try? FileManager.default.removeItem(at: realFile)
        return true
    }

    #if TESTVERSION
    /// Puts the real progress aside, once, and arranges a situation.
    func startDemo(_ scene: DemoScene) {
        if !isDemo {
            guard maySave else { return }
            do {
                try JSONEncoder().encode(state).write(to: realFile, options: .atomic)
            } catch {
                Door.shared.problem = "The demo did not start, because your progress could not be put aside: \(error.localizedDescription)"
                return
            }
            isDemo = true
        }
        let now = Clock.now
        change { $0 = $0.arranged(as: scene, now: now) }
    }

    func endDemo() {
        guard isDemo, bringBackRealFile(),
            let data = try? Data(contentsOf: file), let real = try? JSONDecoder().decode(CoachState.self, from: data) else {
            Door.shared.problem = "Your progress could not be read. It is still safe, so please try again."
            return
        }
        isDemo = false
        change {
            $0 = real
            $0.advance(to: Clock.now)
            $0.note("Demo over", now: Clock.now.date)
        }
    }
    #endif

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
