import Foundation
import Testing
@testable import CoachCore

/// The same numbers for the same seed, so a failure can be repeated.
private struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        var value = state
        value ^= value >> 33
        value = value &* 0xFF51_AFD7_ED55_8CCD
        return value ^ (value >> 33)
    }
}

/// Throws weeks of random events at the rules, also ones that do not make sense,
/// and checks after each that the limits still hold.
@Suite struct RandomTests {
    @Test(arguments: 1...40) func limitsAlwaysHold(seed: Int) throws {
        var dice = Dice(state: UInt64(seed) &* 7919)
        var state = freshState()
        var time = at(10, 12).date
        var inside: String??
        func now() -> Moment { Moment(time, calendar: newYork) }

        for _ in 0..<1000 {
            time += [5.0, 9, 40, 300, 900, 3600, 20_000].randomElement(using: &dice)! * .random(in: 0.5...1.5, using: &dice)
            state.advance(to: now())
            let gate = state.gate(at: now())
            let lastPass = state.today.normalPasses.last
            switch Int.random(in: 0..<16, using: &dice) {
            case 0...3:
                let app = ["Instagram", "Reddit", "TikTok", nil].randomElement(using: &dice)!
                let isStopped = state.appOpened(app, via: "test", now: now())
                switch gate {
                case .free, .running:
                    #expect(!isStopped)
                    inside = .some(app)
                default:
                    // A visit that may have been a locked phone costs less once it is over.
                    #expect(isStopped || state.hasGaps)
                    if isStopped { leave() } else { inside = .some(app) }
                }
            case 4...6:
                if let app = inside { state.appClosed(app, now: now()) }
                inside = nil
            case 7: leave()
            case 8, 9:
                let isEmergency = Bool.random(using: &dice)
                leave()
                let wanted = Int.random(in: -3...99, using: &dice)
                guard let pass = state.startPass(for: instagram, minutes: wanted, isEmergency: isEmergency, now: now())
                else { break }
                #expect(pass.minutes <= Rules.longestPass)
                if case .bedtime = gate { #expect(isEmergency) }
                guard !isEmergency else { break }
                #expect(pass.end <= now().next(minuteOfDay: state.settings.night.start))
                if let lastPass { #expect(pass.start.timeIntervalSince(lastPass.end) >= 900) }
            case 10:
                guard let app = inside else { break }
                time += .random(in: 1...9000, using: &dice)
                state.advance(to: now())
                let visit = state.openVisit(app)
                let isLocked = Bool.random(using: &dice)
                let comes = state.timeChecked(isPhoneLocked: isLocked, now: now())
                #expect(!comes || !isLocked)
                if let visit, visit.end <= time, visit.isOut != true { #expect(comes != isLocked) }
                if isLocked, let signal = state.signal(now: time) { #expect(signal.isQuiet ? signal.end > time : signal.end >= time) }
            case 11: state.setFreeMinutes(.random(in: 1...33, using: &dice) * 15, now: time)
            case 12 where Int.random(in: 0..<6, using: &dice) == 0: state.leaveWeek(now: now())
            case 12: state.startWeek(Challenge.allCases.randomElement(using: &dice)!, isHard: Bool.random(using: &dice), now: now())
            case 13:
                state.seeResult()
                state.answerLess(Bool.random(using: &dice), now: time)
                if Bool.random(using: &dice) { state.seePath() }
                let place = Place.allCases.randomElement(using: &dice)!, before = state.place
                state.choose(place)
                #expect(state.place == (state.has(place) ? place : before))
                state.choose(Costume.allCases.randomElement(using: &dice))
                state.buy(Costume.allCases.randomElement(using: &dice)!, now: now().date)
            default:
                let start = Int.random(in: 0..<1440, using: &dice)
                state.setNight(Night(start: start, end: (start + .random(in: 60...960, using: &dice)) % 1440))
            }
            state.advance(to: now())
            #expect(state.today.normalPasses.count <= Rules.passesPerDay)
            #expect(state.today.passes.count(where: \.isEmergency) <= 1)
            #expect(state.today.freeUsed <= Double(state.settings.mostToday * 60) + 1)
            #expect(state.freeLeft(at: time) <= Double(state.settings.freeMinutes * 60))
            if case .waiting(let end) = state.gate(at: now()) { #expect(end.timeIntervalSince(time) <= 1200) }
            if inside == nil, state.pass?.isRunning(at: time) != true, let signal = state.signalTime(now: time) {
                #expect(signal <= time, "an alarm for an app that was left")
            }
            #expect(state.coins >= 0 && Set(state.costumes).count == state.costumes.count)
            #expect(state.has(state.place) && state.costume.map { state.has($0) } ?? true)
            #expect((1...state.level).contains(state.seenLevel))
            #expect((state.week?.days.count ?? 0) <= Rules.challengeDays)
            let copy = try JSONDecoder().decode(CoachState.self, from: JSONEncoder().encode(state))
            #expect(copy == state)
        }
        // Whatever happened, the next days are open again.
        leave()
        time += 2 * 86_400
        let isOpen = (0..<24).contains { _ in
            time += 3600
            state.advance(to: now())
            if case .free = state.gate(at: now()) { return true }
            return false
        }
        #expect(isOpen)

        func leave() {
            state.cameToFront(now: now())
            if let app = inside { state.appClosed(app, now: now()) }
            inside = nil
        }
    }
}
