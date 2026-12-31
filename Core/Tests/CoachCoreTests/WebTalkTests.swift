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

    // MARK: With a model. The server of the demo does the same as Gatekeeper.swift.

    struct Model: Codable, Equatable {
        var `is`: String
        var minutes: Int
        var reply: String
        var doubt: String
    }
    struct Step: Codable, Equatable {
        var text: String
        var model: Model
        /// What the model wants to say, one try after the other.
        var tries: [String]
        var result: String?
        var asked: String?
        var told: String?
    }
    struct ModelTalk: Codable, Equatable {
        var scene: String
        var steps: [Step]
        /// Also compares every word the model is told. Only a few do, they are long.
        var isFull: Bool?
    }
    struct ModelFile: Codable, Equatable {
        var date: String?
        var clock: String?
        var talks: [ModelTalk]
    }

    @Test func theServerTreatsAModelLikeTheApp() throws {
        let environment = ProcessInfo.processInfo.environment
        let url = environment["MODEL_TALKS"].map { URL(filePath: $0) }
            ?? URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../server/talks.json").standardized
        let old = try JSONDecoder().decode(ModelFile.self, from: Data(contentsOf: url))
        let now = at(10, 18, 10)
        var new = old
        new.date = now.date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
        new.clock = Briefing.clock(now.date)
        var states: [String: CoachState] = [:]
        for (t, talk) in old.talks.enumerated() {
            var state = states[talk.scene] ?? freshState()
            if states[talk.scene] == nil {
                state.setUserName("Sam")
                state = state.arranged(as: try #require(DemoScene(rawValue: talk.scene)), now: now)
                states[talk.scene] = state
            }
            var conversation = Conversation(app: instagram)
            for (s, step) in talk.steps.enumerated() where !conversation.isDecided {
                let decision: Answer.Decision = switch step.model.is { case "talk": .talk; case "ask": .ask; case "deny": .deny; default: .allow }
                let model = Answer(decision: decision, minutes: step.model.minutes, reply: step.model.reply, doubt: step.model.doubt)
                if talk.isFull == true {
                    new.talks[t].steps[s].asked = Briefing.text(for: conversation, reason: step.text, state: state, maxMinutes: 10, now: now)
                }
                let answer = SimpleGatekeeper.check(model, to: step.text, in: conversation, state: state)
                conversation.add(step.text, answer: answer, state: state, maxMinutes: 10, now: now.date)
                var fits = -1
                if let chat = Briefing.chat(for: conversation, state: state, now: now.date) {
                    if talk.isFull == true { new.talks[t].steps[s].told = chat.instructions }
                    for (i, words) in step.tries.enumerated() where fits < 0 {
                        if conversation.say(words, facts: chat.instructions) { fits = i }
                    }
                }
                let turn = try #require(conversation.turns.last)
                let what = switch turn.outcome {
                case .ask: turn.isTalk ? "talk" : "ask"
                case .deny: "deny"
                case .allow(let minutes, _): "allow \(minutes)"
                }
                new.talks[t].steps[s].result = "\(what) \(fits): \(turn.words)\(turn.finding.map { " [\($0.kind): \($0.because)]" } ?? "")"
            }
        }
        if environment["WRITE_TALKS"] != nil {
            let coder = JSONEncoder()
            coder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try coder.encode(new).write(to: url)
            return
        }
        // The time looks different on every machine.
        func same(_ text: String?) -> String? { text?.replacing(/\d+:\d\d(\s?[AP]M)?/, with: "TIME") }
        for (a, b) in zip(new.talks, old.talks) {
            for (x, y) in zip(a.steps, b.steps) {
                #expect(same(x.result) == same(y.result), "\(x.text)")
                #expect(same(x.asked) == same(y.asked) && same(x.told) == same(y.told), "\(x.text)")
            }
        }
    }
}
