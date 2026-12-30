import CoachCore
import Foundation

/// The time, and switches for the walkthrough on a simulator. The switches do
/// not exist in the app that goes on a phone.
enum Clock {
    static var now: Moment { Moment(.now.addingTimeInterval(offset)) }

    #if DEBUG
    private static let offset: TimeInterval = {
        guard let text = Switches["COACH_HOUR"], let hour = Int(text),
            let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now)
        else { return 0 }
        return date.timeIntervalSinceNow
    }()
    #else
    private static let offset: TimeInterval = 0
    #endif
}

#if DEBUG
enum Switches {
    static subscript(_ name: String) -> String? { ProcessInfo.processInfo.environment[name] }

    /// Skips the setup: "free" with free time, "used" without any left.
    static func ready(_ now: Moment) -> CoachState? {
        var state: CoachState
        switch Switches["COACH_READY"] {
        case "free":
            state = CoachState(now: now)
            tryDoor(&state, now)
            state.finishSetup(now: now)
        case "used":
            state = .afterFreeTime(now: now, visit: Switches["COACH_USED"].flatMap(Int.init) ?? 0)
            tryDoor(&state, now)
        default: return nil
        }
        state.setUserName("Sam")
        return state
    }

    /// All automations seem to work.
    private static func tryDoor(_ state: inout CoachState, _ now: Moment) {
        let earlier = Moment(now.date.addingTimeInterval(-60))
        _ = state.appOpened("Instagram", via: "sample", now: earlier)
        state.appClosed("Instagram", now: Moment(earlier.date.addingTimeInterval(5)))
        _ = state.timeChecked(isPhoneLocked: false, now: now)
        state.cameToFront(now: now)
    }

    /// Starts from a made up history.
    static func sample(_ now: Moment) -> CoachState? {
        guard let text = Switches["COACH_DAYS"], let days = Int(text) else { return nil }
        let start = now.date.addingTimeInterval(TimeInterval(-days * 86_400))
        var state = CoachState(now: Moment(start))
        tryDoor(&state, Moment(start))
        state.finishSetup(now: Moment(start))
        state.setUserName("Sam")
        let week = Switches["COACH_WEEK"].flatMap(Challenge.init)
        for day in 0...days {
            let then = Moment(start.addingTimeInterval(TimeInterval(day * 86_400)))
            state.advance(to: then)
            // A week that ends on the last day waits to be seen.
            if day < days, state.runningWeek == nil { state.startWeek(week ?? .fewer, isHard: week != nil, now: then) }
        }
        return state
    }

    /// A gatekeeper that follows a script: the model does not run on a simulator.
    static func answer(to reason: String) -> Answer? {
        guard Switches["COACH_SCRIPT"] != nil else { return nil }
        return switch reason {
        case "Check something quick": Answer(decision: .ask, minutes: 0, reply: "What do you want to look at?")
        case "What is the capital of Japan?": Answer(decision: .talk, minutes: 0, reply: "Tokyo. And what do you need in there?")
        case "Something for homework": Answer(decision: .ask, minutes: 0, reply: "What is it about?")
        case "Just bored", "Still bored":
            Answer(decision: .deny, minutes: 0, reply: "Boredom passes on its own. Try the window first.")
        case "Now it is for a party":
            Answer(decision: .deny, minutes: 0, reply: "", doubt: "First it was homework, now it is a party.")
        case "I only used it for 5 minutes today":
            Answer(decision: .allow, minutes: 6, reply: "Fine.", claim: .minutesUsed(5))
        default: Answer(decision: .allow, minutes: 6, reply: "Reply, then come back.")
        }
    }
}
#endif
