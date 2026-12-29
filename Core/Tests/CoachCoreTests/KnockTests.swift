import Foundation
import Testing
@testable import CoachCore

/// A phone in a hand: gravity, a little trembling, and jolts at the given times.
private struct Phone {
    var jolts: [(time: Double, strength: Double)] = []
    var touches: [Double] = []
    var shaking = 0.01

    /// Plays everything at 100 Hz. Returns the strengths of the knocks.
    func play(_ detector: inout KnockDetector, for seconds: Double = 4) -> [Double] {
        var knocks: [Double] = [], waiting = touches.sorted()
        for step in 0..<Int(seconds * 100) {
            let time = Double(step) / 100
            while let touch = waiting.first, touch <= time {
                waiting.removeFirst()
                if let knock = detector.touch(at: touch) { knocks.append(knock) }
            }
            var z = -0.8 + shaking * sin(time * 40)
            // A knock rings for a few hundredths of a second.
            for jolt in jolts where time >= jolt.time && time < jolt.time + 0.05 {
                z += jolt.strength * (Int((time - jolt.time) * 100 + 0.5).isMultiple(of: 2) ? 1 : -0.6)
            }
            if let knock = detector.moved(x: 0.1, y: -0.6, z: z, at: time) { knocks.append(knock) }
        }
        return knocks
    }
}

@Suite struct KnockTests {
    private let times = [1.0, 1.4, 1.8]

    @Test(arguments: [-0.04, 0, 0.03, 0.08]) func threeKnocksAreFelt(delay: Double) {
        var detector = KnockDetector()
        let knocks = Phone(jolts: times.map { ($0 + delay, 0.4) }, touches: times).play(&detector)
        #expect(knocks.count == 3)
        #expect(detector.count == 3)
    }

    @Test func softTapsAreNotKnocks() {
        var detector = KnockDetector()
        #expect(Phone(jolts: times.map { ($0, 0.03) }, touches: times).play(&detector).isEmpty)
    }

    @Test func aPhoneThatIsPutDownIsNotKnockedOn() {
        var detector = KnockDetector()
        #expect(Phone(jolts: times.map { ($0, 2) }, touches: [2.5]).play(&detector).isEmpty)
    }

    @Test func walkingAndTappingIsNotKnocking() {
        var detector = KnockDetector()
        #expect(Phone(touches: times, shaking: 0.25).play(&detector).isEmpty)
    }

    @Test func aBounceCountsOnce() {
        var detector = KnockDetector()
        let knocks = Phone(jolts: times.map { ($0, 0.4) }, touches: times + times.map { $0 + 0.05 }).play(&detector)
        #expect(knocks.count == 3)
    }

    @Test func aBounceWhileLearningCountsOnce() {
        var detector = KnockDetector(learns: true)
        let knocks = Phone(jolts: times.map { ($0, 0.4) }, touches: times + times.map { $0 + 0.1 }).play(&detector)
        #expect(knocks.count == 3)
    }

    @Test func gentleTapsCannotBeLearned() {
        var detector = KnockDetector(learns: true)
        #expect(Phone(jolts: times.map { ($0, 0.06) }, touches: times).play(&detector).isEmpty)
    }

    /// The app was busy, so all touches come at once and the motion after them.
    @Test(arguments: [true, false]) func knocksThatArriveLateCountToo(learns: Bool) {
        var detector = KnockDetector(learns: learns)
        for time in times { _ = detector.touch(at: time) }
        #expect(Phone(jolts: times.map { ($0, 0.4) }).play(&detector).count == 3)
    }

    @Test func aLongPauseStartsAgain() {
        var detector = KnockDetector()
        _ = Phone(jolts: [(1, 0.4), (1.4, 0.4), (3, 0.4)], touches: [1, 1.4, 3]).play(&detector)
        #expect(detector.count == 1)
    }

    @Test func theAppLearnsHowStrongYouKnock() throws {
        var learning = KnockDetector(learns: true)
        let gentle = Phone(jolts: times.map { ($0, 0.21) }, touches: times)
        let strengths = gentle.play(&learning)
        #expect(strengths.count == 3)
        var state = freshState()
        state.learnKnock(strengths)
        let limit = try #require(state.settings.neededKnock)
        var detector = KnockDetector(limit: limit)
        #expect(gentle.play(&detector).count == 3)
        state.learnKnock([1])
        #expect(state.settings.neededKnock == limit, "one knock is not enough to learn from")
        state.learnKnock([9, 9, 9])
        #expect(state.settings.neededKnock == 0.8, "nobody has to hit the phone")
    }

    /// Half as strong as the weakest learned knock is only a touch.
    @Test func firmTouchesAreNotKnocks() throws {
        var state = freshState()
        state.learnKnock([0.6, 0.7, 0.65])
        var detector = KnockDetector(limit: try #require(state.settings.neededKnock))
        #expect(Phone(jolts: times.map { ($0, 0.2) }, touches: times).play(&detector).isEmpty)
        #expect(Phone(jolts: times.map { ($0 + 5, 0.4) }, touches: times.map { $0 + 5 }).play(&detector, for: 9).count == 3)
    }

    @Test func aKnockLearnedByAnEarlierVersionBecomesStricter() {
        var state = freshState()
        state.settings.knockLimit = 0.3
        #expect(abs(state.settings.neededKnock! - 0.39) < 0.001)
        state.learnKnock([0.5, 0.5, 0.5])
        #expect(abs(state.settings.neededKnock! - 0.325) < 0.001)
    }

    /// Real knocks are never equally strong.
    @Test func softerKnocksAfterTheFirstCount() throws {
        var state = freshState()
        state.learnKnock([0.6, 0.7, 0.65])
        let limit = try #require(state.settings.neededKnock)
        var detector = KnockDetector(limit: limit)
        #expect(Phone(jolts: [(1, 0.32), (1.4, 0.22), (1.8, 0.2)], touches: times).play(&detector).count == 3)
        // The softer ones alone do nothing, and a pause makes it strict again.
        detector = KnockDetector(limit: limit)
        #expect(Phone(jolts: times.map { ($0, 0.22) }, touches: times).play(&detector).isEmpty)
        detector = KnockDetector(limit: limit)
        #expect(Phone(jolts: [(1, 0.32), (2.5, 0.22)], touches: [1, 2.5]).play(&detector).count == 1)
    }

    @Test func everyKnockIsCountedOnlyOnce() {
        var detector = KnockDetector(learns: true)
        #expect(Phone(jolts: times.map { ($0, 1) }, touches: times).play(&detector).count == 3)
        #expect(detector.count == 3)
    }
}
