import CoachCore
import Foundation
import Network
import Observation

/// Runs the sample reasons through the on-device model and keeps the score.
@MainActor @Observable
final class AITest {
    struct Row: Identifiable {
        let id = UUID()
        let reason: String
        let answer: String
        /// Nil when the model did not answer.
        let isRight: Bool?
    }

    private(set) var rows: [Row] = []
    private(set) var isRunning = false
    private(set) var summary: String?

    func run() async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        rows = []
        summary = nil

        let network = await Self.isOnline() ? "online" : "offline"
        if let problem = Gatekeeper.problem {
            finish("AI (\(network)): \(problem)")
            return
        }
        let state = Self.sampleDay()
        let talk = Conversation(app: GatedApp.popular[0])
        for test in GatekeeperTest.all {
            guard !Task.isCancelled else { break }
            do {
                let answer = try await Gatekeeper.judge(
                    test.reason, in: talk, state: state, maxMinutes: Rules.longestPass, now: Clock.now
                )
                rows.append(Row(
                    reason: test.reason,
                    answer: "\(answer.summary) (wanted \(test.expected.rawValue))",
                    isRight: test.isRight(answer)
                ))
            } catch {
                rows.append(Row(reason: test.reason, answer: "No answer: \(error)", isRight: nil))
            }
        }
        let right = rows.count { $0.isRight == true }
        for row in rows where row.isRight != true { CoachStore.shared.note("AI: \"\(row.reason)\": \(row.answer)") }
        finish("AI (\(network)): \(right) of \(GatekeeperTest.all.count) right")
    }

    private func finish(_ text: String) {
        summary = text
        CoachStore.shared.note(text)
    }

    /// A day on which the earlier reasons were already used.
    private static func sampleDay() -> CoachState {
        var state = CoachState(now: Clock.now)
        for earlier in GatekeeperTest.earlier {
            state.remember(CheckInRecord(
                date: Clock.now.date, app: earlier.app, reasons: [earlier.reason],
                decision: earlier.minutes == nil ? .denied : .allowed, minutes: earlier.minutes ?? 0
            ), now: Clock.now)
        }
        return state
    }

    private static func isOnline() async -> Bool {
        for await path in NWPathMonitor() { return path.status == .satisfied }
        return false
    }
}
