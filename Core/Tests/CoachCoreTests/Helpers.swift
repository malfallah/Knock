import Foundation
@testable import CoachCore

let newYork: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
}()

/// A moment in January 2027. "day" can run past the end of the month.
func at(_ day: Int, _ hour: Int, _ minute: Int = 0, _ second: Double = 0, month: Int = 1, in calendar: Calendar = newYork) -> Moment {
    let date = calendar.date(from: DateComponents(year: 2027, month: month, day: day, hour: hour, minute: minute))!
    return Moment(date.addingTimeInterval(second), calendar: calendar)
}

let instagram = GatedApp(named: "Instagram")!
let reddit = GatedApp(named: "Reddit")!

/// A day on which the free time is already used up, so the gatekeeper is at work.
func newState(_ now: Moment = at(10, 12)) -> CoachState {
    var state = freshState(now)
    state.settings.freeMinutes = 0
    return state
}

/// A set up app with 3 hours of free time.
func freshState(_ now: Moment = at(10, 12)) -> CoachState {
    var state = CoachState(now: now)
    state.settings.freeMinutes = 180
    state.finishSetup(now: now)
    return state
}

extension Moment {
    var day: Int { day(.standard) }
}

func allow(_ minutes: Int, _ reply: String = "Fair.") -> Answer {
    Answer(decision: .allow, minutes: minutes, reply: reply)
}
let ask = Answer(decision: .ask, minutes: 0, reply: "Checking what?")
let deny = Answer(decision: .deny, minutes: 0, reply: "No.")

extension CoachState {
    func signalTime(now: Date) -> Date? { signal(now: now)?.end }
}
