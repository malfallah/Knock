import Foundation
import Testing
@testable import CoachCore

@Suite struct DemoTests {
    /// At any time of the day, every scene is what it says.
    @Test(arguments: [0, 3, 6, 7, 12, 17, 22, 23]) func everySceneIsWhatItSays(hour: Int) {
        let now = at(10, hour, 17, 31)
        var real = freshState(at(9, 12))
        real.setUserName("Sam")
        real.advance(to: now)
        for free in [30, 120, 480] {
            real.settings.freeMinutes = free
            for scene in DemoScene.allCases {
                var state = real.arranged(as: scene, now: now)
                let before = state
                // Opening our app must not end the scene.
                state.advance(to: now)
                state.cameToFront(now: now)
                #expect(state.today == before.today, "\(scene) at \(hour)")
                #expect(state.settings.userName == "Sam" && state.apps == real.apps && state.isSetUp)
                #expect(state.settings.freeMinutes == free && state.settings.night.isAllowed)
                let gate = state.gate(at: now)
                switch scene {
                case .free: #expect(gate == .free(Double(free * 60)))
                case .lastMinute, .challengeLimit:
                    guard case .free(let left) = gate else { Issue.record("\(scene) \(gate)"); continue }
                    #expect(abs(left - 90) < 1)
                    // The signal comes when it should.
                    let isStopped = state.appOpened(state.apps[0].name, via: "test", now: now)
                    #expect(!isStopped)
                    #expect(abs((state.signal(now: now.date)?.end.timeIntervalSince(now.date) ?? 0) - 90) < 1)
                case .used, .sameReason: #expect(gate == .open(maxMinutes: 10))
                case .waiting: guard case .waiting = gate else { Issue.record("\(scene) \(gate)"); continue }
                case .noPasses: guard case .done = gate else { Issue.record("\(scene) \(gate)"); continue }
                case .bedtime: guard case .bedtime = gate else { Issue.record("\(scene) \(gate)"); continue }
                case .challenge: guard case .held = gate else { Issue.record("\(scene) \(gate)"); continue }
                case .perfectWeek: #expect(state.finishedWeek?.isPerfect == true && state.coins > 0)
                default: #expect(state.level == scene.level && state.seenLevel == state.level - 1)
                }
                // From one scene to any other, and it can be saved.
                let next = state.arranged(as: .used, now: now)
                #expect(next.gate(at: now) == .open(maxMinutes: 10))
                let copy = try? JSONDecoder().decode(CoachState.self, from: JSONEncoder().encode(state))
                #expect(copy?.level == state.level)
            }
        }
    }

    @Test func theScenesOfTheTalk() {
        let now = at(10, 12), state = freshState().arranged(as: .sameReason, now: now)
        var talk = Conversation(app: state.apps[0])
        talk.add("Reply to Lina about dinner", answer: allow(4), state: state, maxMinutes: 10, now: now.date)
        guard case .ask(let question) = talk.outcome else { Issue.record("no question"); return }
        #expect(question.hasPrefix("You had a pass"))
        talk = Conversation(app: state.apps[0])
        talk.add("First time today", answer: ask, state: state, maxMinutes: 10, now: now.date)
        #expect(talk.turns.last?.finding?.kind == .untrue)
    }

    @Test func theLastLevelPaysForEverything() {
        let state = freshState().arranged(as: .level40, now: at(10, 12))
        #expect(state.coins == 4_000 && state.newTitle == .diamond && Rank.allCases.allSatisfy { state.has($0) })
        #expect(freshState().arranged(as: .level5, now: at(10, 12)).lessMinutes == 165)
    }
}
