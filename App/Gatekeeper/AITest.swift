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
        /// Nil when there is no right answer, as for a reason typed by hand.
        let isRight: Bool?
    }

    private(set) var rows: [Row] = []
    private(set) var isRunning = false
    private(set) var summary: String?

    func runSamples() async {
        await run(RepeatCheck.all.map { ($0.reason, $0.isRepeat) })
    }

    func run(ownReason: String) async {
        await run([(ownReason, nil)])
    }

    private func run(_ cases: [(reason: String, isRepeat: Bool?)]) async {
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

        let start = ContinuousClock.now
        var answered = 0
        for item in cases {
            do {
                let verdict = try await Gatekeeper.judge(
                    reason: item.reason, app: .instagram, earlier: RepeatCheck.earlier
                )
                answered += 1
                let answer = "\(verdict.repeated ? "repeat" : "new"), \(verdict.decision), "
                    + "\(verdict.minutes) min: \(verdict.reply)"
                rows.append(Row(
                    reason: item.reason,
                    answer: answer,
                    isRight: item.isRepeat.map { $0 == verdict.repeated }
                ))
            } catch {
                rows.append(Row(
                    reason: item.reason, answer: "Error: \(error)",
                    isRight: item.isRepeat == nil ? nil : false
                ))
            }
            ProbeStore.shared.note("AI: \"\(item.reason)\" → \(rows.last?.answer ?? "")")
        }
        let time = (ContinuousClock.now - start).formatted(.units(allowed: [.seconds], width: .narrow))
        let checked = rows.compactMap(\.isRight)
        let score = checked.isEmpty ? "" : ", \(checked.filter { $0 }.count) of \(checked.count) right"
        finish("AI (\(network)): \(answered) of \(cases.count) answered\(score), \(time)")
    }

    private func finish(_ text: String) {
        summary = text
        ProbeStore.shared.note(text)
    }

    private static func isOnline() async -> Bool {
        for await path in NWPathMonitor() { return path.status == .satisfied }
        return false
    }
}
