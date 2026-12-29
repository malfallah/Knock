import Foundation

/// What can be tried for a week. A day only counts if the limits were kept too.
public enum Challenge: String, Codable, CaseIterable, Sendable {
    /// Less time in the apps than usual.
    case lighter
    /// At most one pass a day, or none.
    case fewer
    /// No app in the last time before bedtime.
    case evenings
}

/// What a challenge asks for. It depends on the free time: with much of it,
/// there is more to give up.
public struct Goal: Codable, Equatable, Sendable {
    /// The most minutes a day, for the lighter week.
    public let minutes: Int
    /// The most passes a day.
    public let passes: Int
    /// Minutes before bedtime without the apps.
    public let evening: Int

    /// `usual` is the use of the last days, if enough of them are known.
    init(freeMinutes: Int, usual: Int?) {
        let isMuch = freeMinutes > Rules.muchFreeTime
        let share = isMuch ? 70 : freeMinutes > Rules.littleFreeTime ? 80 : 90
        minutes = max(10, min(usual ?? freeMinutes, freeMinutes) * share / 100 / 5 * 5)
        passes = isMuch ? 0 : 1
        evening = isMuch ? 120 : 60
    }
}

/// The challenge that is going on, or the last one.
public struct Week: Codable, Equatable, Sendable {
    public let challenge: Challenge
    public let goal: Goal
    /// What it earned so far.
    public internal(set) var experience = 0
    /// One for each day so far: whether it was good.
    public internal(set) var days: [Bool] = []
    /// The last day that was judged. A day never counts twice, whatever the clock does.
    var lastDay: Int
    var isSeen: Bool?

    public var goodDays: Int { days.count(where: \.self) }
    public var isOver: Bool { days.count >= Rules.challengeDays }
    public var isPerfect: Bool { goodDays >= Rules.challengeDays }
}

/// Something that a level brings. Levels are never lost, so gifts are not either.
public protocol Gift: Sendable {
    var level: Int { get }
}

/// What can be seen through the keyhole, in the order of the path.
public enum Place: String, Codable, CaseIterable, Gift {
    case hills, seaside, desert, snow, city, moon

    public var level: Int {
        max(1, (Self.allCases.firstIndex(of: self) ?? 0) * Rules.gateLevels)
    }
}

/// What the gatekeeper can wear.
public enum Costume: String, Codable, CaseIterable, Gift {
    case explorer, chef, ninja, pirate, hero, knight, wizard, sorcerer, racer, king, astronaut

    public var level: Int {
        switch self {
        case .explorer: 2
        case .chef: 4
        case .ninja: 7
        case .pirate: 9
        case .hero: 12
        case .knight: 14
        case .wizard: 17
        case .sorcerer: 19
        case .racer: 22
        case .king: 24
        case .astronaut: Rules.pathEnd
        }
    }
}

/// A name of honor. The last one that was reached counts.
public struct Honor: Gift, Equatable {
    public let level: Int
    public let name: String

    public static let all = [
        (1, "Newcomer"), (3, "Door Opener"), (6, "Calm Mind"), (8, "Habit Breaker"), (11, "Wave Rider"),
        (13, "Time Saver"), (16, "Trail Finder"), (18, "Peak Climber"), (21, "City Light"), (23, "Focus Hero"),
        (26, "Moonwalker"), (27, "Star Gazer"), (28, "Keeper of Time"), (29, "Legend"), (30, "Master of Time"),
    ].map { Honor(level: $0.0, name: $0.1) }
}

/// Comes with a perfect week, and stays. In this order.
public enum Visitor: String, CaseIterable, Sendable { case balloon, birds, kite }

/// What was earned, and what was chosen of it. Everything else follows from the
/// experience. Nothing here ever gives more time.
struct Rewards: Codable, Equatable, Sendable {
    var experience = 0
    var perfectWeeks = 0
    var place = Place.hills
    var costume: Costume?
    /// The level up to which the path was walked on the screen.
    var seenLevel = 1
}

/// The trees of earlier versions. Every day they grew becomes experience.
struct OldTree: Codable, Equatable, Sendable {
    let goal: Int
    /// Nil for a finished one.
    var kept: Int?

    var days: Int { max(0, kept ?? goal) }
}

extension CoachState {
    // MARK: Rewards

    public var experience: Int { rewards?.experience ?? 0 }
    public var level: Int { 1 + experience / Rules.levelSize }
    /// The part of the next level that is done.
    public var levelProgress: Int { experience % Rules.levelSize }
    /// Lower than the level until the path was looked at.
    public var seenLevel: Int { min(rewards?.seenLevel ?? 1, level) }

    public var place: Place { rewards?.place ?? .hills }
    public var costume: Costume? { rewards?.costume }
    public var title: Honor { Honor.all.last(where: has) ?? Honor.all[0] }
    public var visitors: [Visitor] { Array(Visitor.allCases.prefix(rewards?.perfectWeeks ?? 0)) }
    /// Whether the last perfect week brought someone. After the third nobody is left.
    public var visitorIsNew: Bool { (1...Visitor.allCases.count).contains(rewards?.perfectWeeks ?? 0) }

    public func has(_ gift: some Gift) -> Bool { gift.level <= level }

    public mutating func choose(_ place: Place) { if has(place) { changeRewards { $0.place = place } } }

    /// Nil takes it off.
    public mutating func choose(_ costume: Costume?) {
        if costume.map({ has($0) }) ?? true { changeRewards { $0.costume = costume } }
    }

    public mutating func seePath() { if seenLevel < level { changeRewards { [level] in $0.seenLevel = level } } }

    private mutating func changeRewards(_ change: (inout Rewards) -> Void) {
        var mine = rewards ?? Rewards()
        change(&mine)
        rewards = mine
    }

    /// Turns the trees of earlier versions into experience, once.
    mutating func tradeTrees(now: Date) {
        let days = (tree?.days ?? 0) + (grove ?? []).map(\.days).reduce(0, +)
        tree = nil
        grove = nil
        guard days > 0 else { return }
        changeRewards { $0.experience += days * Rules.experience(minutes: Rules.standardFreeMinutes) }
        note("\(days) days of trees became experience", now: now)
    }

    // MARK: Challenge

    /// The result of the last week, until it was seen.
    public var finishedWeek: Week? { week.flatMap { $0.isOver && $0.isSeen != true ? $0 : nil } }
    public var runningWeek: Week? { week.flatMap { $0.isOver ? nil : $0 } }

    public mutating func seeResult() { if week?.isOver == true { week?.isSeen = true } }

    /// What the next challenge would ask for.
    public var nextGoal: Goal {
        let known = recentMinutes ?? []
        return Goal(
            freeMinutes: settings.freeMinutes, usual: known.count >= 3 ? known.reduce(0, +) / known.count : nil
        )
    }

    /// Experience for a good day of this challenge. Free time that was lowered
    /// today still counts as it was.
    public func experience(for challenge: Challenge, goal: Goal) -> Int {
        Rules.experience(minutes: challenge == .lighter ? min(goal.minutes, settings.mostToday) : settings.mostToday)
    }

    public mutating func startWeek(_ challenge: Challenge, now: Moment) {
        advance(to: now)
        guard isSetUp, runningWeek == nil else { return }
        let day = today.number
        var new = Week(challenge: challenge, goal: nextGoal, lastDay: day)
        // A day that is lost already is not a fair start, so tomorrow is the first one.
        // The day the last week ended with was counted by it.
        if isGood(new, at: now.date), day > (week?.lastDay ?? .min) { new.lastDay = day - 1 }
        week = new
        note("Challenge started: \(challenge.rawValue)", now: now.date)
    }

    /// Whether the challenge counts today, or starts tomorrow.
    public var countsToday: Bool { week.map { today.number > $0.lastDay } ?? false }

    /// Whether today is good for the challenge so far.
    public func isTodayGood(at now: Date) -> Bool { week.map { isGood($0, at: now) } ?? true }

    private func isGood(_ week: Week, at now: Date) -> Bool {
        guard today.wasKept else { return false }
        return switch week.challenge {
        case .lighter: usedSeconds(at: now) <= Double(week.goal.minutes * 60) + Rules.grace
        case .fewer: today.normalPasses.count <= week.goal.passes
        case .evenings: (today.lastOpening ?? .max) >= week.goal.evening
        }
    }

    /// Closes the books on one day. A day without our app has nothing against it.
    mutating func judge(_ day: Int, isToday: Bool, now: Date) {
        guard var week, !week.isOver, day > week.lastDay else { return }
        let good = isToday ? isGood(week, at: now) : true
        week.lastDay = day
        week.days.append(good)
        // All seven days are worth ten.
        let earned = !good ? 0 : experience(for: week.challenge, goal: week.goal) * (week.isPerfect ? 4 : 1)
        week.experience += earned
        self.week = week
        changeRewards {
            $0.experience += earned
            if week.isPerfect { $0.perfectWeeks += 1 }
        }
        note(good ? "A good day, \(earned) XP" : "Not a good day, the challenge goes on", now: now)
        if week.isOver { note("Challenge over, \(week.goodDays) good days", now: now) }
    }
}
