import Foundation

/// A situation to try out in a test version. The clock stays right, because alarms and
/// notifications need the real time. The day is arranged around it instead.
public enum DemoScene: String, CaseIterable, Sendable {
    case free, lastMinute, used, sameReason, waiting, noPasses, bedtime
    case challenge, challengeLimit, perfectWeek
    case level5, level10, level20, level30, level40

    public var level: Int? { rawValue.hasPrefix("level") ? Int(rawValue.dropFirst(5)) : nil }
}

extension CoachState {
    /// The names, the apps and the door stay as they are.
    public func arranged(as scene: DemoScene, now: Moment) -> CoachState {
        var state = self
        if let level = scene.level {
            state.week = nil
            // One level to walk, and what it brings to see.
            state.rewards = Rewards(
                experience: (level - 1) * 100, perfectWeeks: min(3, level / 5), askedLevel: level - 1, seenLevel: level - 1
            )
            state.note("Demo: level \(level)", now: now.date)
            return state
        }
        let minute = now.minuteOfDay
        // How long until the night starts, in minutes. It ends eight hours later. The day began
        // on this date if it can, because "today" is only checked then.
        let untilNight = switch scene {
        case .bedtime: -60
        case .challenge: 90
        default: 960 - max(180, min(600, minute))
        }
        state.settings.night = Night(start: (minute + untilNight + 1440) % 1440, end: (minute + untilNight + 480 + 1440) % 1440)
        state.settings.nextNight = nil
        state.startDemoDay(began: now.last(minuteOfDay: state.settings.night.end), now: now)
        state.week = nil

        let free = Double(state.settings.freeMinutes * 60), app = state.apps.first?.name ?? "Instagram"
        func spend(_ seconds: Double, visits: Int) {
            state.today.freeUsed = min(free, seconds)
            state.today.uses[app] = .init(visits: visits, seconds: seconds)
        }
        func pass(minutesAgo: Int, reason: String) {
            let end = now.date.addingTimeInterval(TimeInterval(-minutesAgo * 60)), start = end.addingTimeInterval(-240)
            let pass = Pass(id: UUID(), app: app, start: start, end: end, isEmergency: false)
            var talk = CheckInRecord(date: start, app: app, reasons: [reason], decision: .allowed, minutes: 4)
            talk.passID = pass.id
            state.today.passes.append(pass)
            state.today.checkIns.append(talk)
        }
        func week(_ challenge: Challenge, isHard: Bool, days: Int, until last: Int) {
            var week = Week(challenge: challenge, goal: state.nextGoal(isHard: isHard), isHard: isHard, lastDay: last)
            week.days = Array(repeating: true, count: days)
            week.experience = state.experience(for: challenge, goal: week.goal, isHard: isHard) * days
            week.coins = state.coins(for: week.experience)
            state.week = week
        }

        switch scene {
        case .free, .bedtime: break
        case .lastMinute: spend(free - 90, visits: 3)
        case .used: spend(free, visits: 4)
        case .sameReason:
            spend(free, visits: 4)
            pass(minutesAgo: 30, reason: "Reply to Lina about dinner")
        case .waiting:
            spend(free, visits: 4)
            pass(minutesAgo: 1, reason: "Find the opening hours of the bakery")
        case .noPasses:
            spend(free, visits: 4)
            pass(minutesAgo: 120, reason: "Reply to Lina about dinner")
            pass(minutesAgo: 80, reason: "Find the opening hours of the bakery")
            pass(minutesAgo: 40, reason: "Send Sam the address of the dentist")
        case .challenge: week(.evenings, isHard: true, days: 3, until: state.today.number - 1)
        case .challengeLimit:
            week(.lighter, isHard: false, days: 4, until: state.today.number - 1)
            if let goal = state.week?.goal.minutes { spend(Double(goal * 60) - 90, visits: 3) }
        case .perfectWeek:
            week(.fewer, isHard: false, days: 6, until: state.today.number - 2)
            state.judge(state.today.number - 1, isToday: false, now: now.date)
        case .level5, .level10, .level20, .level30, .level40: break
        }
        state.note("Demo: \(scene.rawValue)", now: now.date)
        return state
    }
}
