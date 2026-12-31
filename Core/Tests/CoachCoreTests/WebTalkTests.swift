import Foundation
import Testing
@testable import CoachCore

/// The demo on the website answers with the same rules, written again for the browser.
/// Here the app gives its answers to many talks, and `site/check.js` wants the same ones
/// from the page. After a change of the rules, write them again with WRITE_TALKS=1.
@Suite struct WebTalkTests {
    struct Use: Codable, Equatable {
        var visits: Int
        var seconds: Double
    }
    struct Said: Codable, Equatable {
        var reasons: [String]
        var time: String
        var isUsed: Bool
    }
    /// What the app knows on that day.
    struct Known: Codable, Equatable {
        var user: String
        var keeper: String
        var apps: [String]
        var passesLeft: Int
        var hasEmergencyPass: Bool
        var most: Int
        var use: Use
        var checkIns: [Said]
    }
    struct Talk: Codable, Equatable {
        var scene: String
        var lines: [String]
        var answers: [String]?
    }
    struct File: Codable, Equatable {
        var scenes: [String: Known]?
        var talks: [Talk]
    }

    @Test func thePageSaysWhatTheAppSays() throws {
        // Another file can be named to compare more talks than are kept here.
        let url = ProcessInfo.processInfo.environment["TALKS"].map { URL(filePath: $0) } ?? URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../site/talks.json").standardized
        let old = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
        let now = at(10, 18, 10)
        var states: [String: CoachState] = [:], new = File(scenes: [:], talks: [])
        for scene in Set(old.talks.map(\.scene)) {
            var state = freshState()
            state.setUserName("Sam")
            state = state.arranged(as: try #require(DemoScene(rawValue: scene)), now: now)
            states[scene] = state
            let use = state.use(of: instagram, now: now.date)
            new.scenes?[scene] = Known(
                user: "Sam", keeper: state.settings.keeperName, apps: state.apps.map(\.name), passesLeft: state.passesLeft,
                hasEmergencyPass: state.hasEmergencyPass, most: 10, use: .init(visits: use.visits, seconds: use.seconds),
                checkIns: state.checkIns.map { .init(reasons: $0.reasons, time: "TIME", isUsed: $0.decision == .allowed && $0.passID != nil) }
            )
        }
        for talk in old.talks {
            let state = try #require(states[talk.scene])
            var conversation = Conversation(app: instagram), answers: [String] = []
            for line in talk.lines where !conversation.isDecided {
                let answer = SimpleGatekeeper.judge(line, in: conversation, state: state)
                conversation.add(line, answer: answer, state: state, maxMinutes: 10, now: now.date)
                let turn = try #require(conversation.turns.last)
                let what = switch turn.outcome {
                case .ask: "ask"
                case .deny: "deny"
                case .allow(let minutes, _): "allow \(minutes)"
                }
                // The time looks different on every machine.
                let words = turn.words.replacing(/\d+:\d\d(\s?[AP]M)?/, with: "TIME")
                let finding = turn.finding.map { " [\($0.kind): \($0.kind == .untrue ? $0.said + ", " : "")\($0.because)]" } ?? ""
                answers.append("\(what): \(words)\(finding)\(conversation.offersEmergency ? " +" : "")")
            }
            new.talks.append(Talk(scene: talk.scene, lines: talk.lines, answers: answers))
        }
        if ProcessInfo.processInfo.environment["WRITE_TALKS"] != nil {
            let coder = JSONEncoder()
            coder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try coder.encode(new).write(to: url)
            return
        }
        #expect(new.scenes == old.scenes)
        for (new, old) in zip(new.talks, old.talks) { #expect(new == old) }
    }
}
