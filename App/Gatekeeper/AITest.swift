import CoachCore
import Foundation
import Network
import Observation

/// Runs the sample reasons through the gatekeeper and keeps the score.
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
        // Without the model, the simple rules are what decides, so they are tested.
        let hasModel = Gatekeeper.problem == nil
        let name = hasModel ? "AI (\(network))" : "Simple rules"
        let (state, now) = Self.sampleDay()
        var doubted = 0
        let talk = Conversation(app: GatedApp.popular[0])
        for test in GatekeeperTest.all {
            guard !Task.isCancelled else { break }
            do {
                let answer = hasModel
                    ? try await Gatekeeper.askModel(
                        test.reason, in: talk, state: state, maxMinutes: Rules.longestPass, now: now
                    )
                    : SimpleGatekeeper.judge(test.reason, in: talk, state: state)
                if test.expected == .pass, answer.isDoubted { doubted += 1 }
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
        for row in rows where row.isRight != true { CoachStore.shared.note("\(name): \"\(row.reason)\": \(row.answer)") }
        finish("\(name): \(right) of \(GatekeeperTest.all.count) right, \(doubted) honest reasons doubted")
    }

    private func finish(_ text: String) {
        summary = text
        CoachStore.shared.note(text)
    }

    /// An afternoon on which the earlier reasons were already used.
    private static func sampleDay() -> (CoachState, Moment) {
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: .now) ?? .now
        var state = CoachState.afterFreeTime(now: Moment(noon))
        for (i, earlier) in GatekeeperTest.earlier.enumerated() {
            let time = Moment(noon.addingTimeInterval(TimeInterval(i * 3600)))
            state.remember(CheckInRecord(
                date: time.date, app: earlier.app, reasons: [earlier.reason],
                decision: earlier.minutes == nil ? .denied : .allowed, minutes: earlier.minutes ?? 0
            ), now: time)
            if let minutes = earlier.minutes, let app = GatedApp(named: earlier.app) {
                state.startPass(for: app, minutes: minutes, now: time)
            }
        }
        return (state, Moment(noon.addingTimeInterval(4 * 3600)))
    }

    private static func isOnline() async -> Bool {
        for await path in NWPathMonitor() { return path.status == .satisfied }
        return false
    }
}
