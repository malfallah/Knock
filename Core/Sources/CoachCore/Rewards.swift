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

/// What can be seen through the keyhole. The first one is there from the start.
public enum Place: String, Codable, CaseIterable, Sendable {
    case hills, seaside, snow, desert, city, moon

    public var price: Int {
        switch self {
        case .hills: 0
        case .seaside: 5
        case .snow, .desert: 8
        case .city: 12
        case .moon: 15
        }
    }
}

/// The colors of the gatekeeper.
public enum Coat: String, Codable, CaseIterable, Sendable {
    case forest, clay, ocean, plum

    public var price: Int { self == .forest ? 0 : 3 }
}

/// Comes with a perfect week, and stays. In this order.
public enum Visitor: String, CaseIterable, Sendable { case balloon, birds, kite }

/// Everything that was earned. Keys never buy time.
struct Rewards: Codable, Equatable, Sendable {
    var experience = 0
    var keys = 0
    var perfectWeeks = 0
    var places: [Place] = [.hills]
    var coats: [Coat] = [.forest]
    var place = Place.hills
    var coat = Coat.forest

    /// Every new level comes with keys.
    mutating func earn(_ amount: Int) {
        let before = experience / Rules.levelSize
        experience += amount
        keys += (experience / Rules.levelSize - before) * Rules.levelKeys
    }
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
    public var keys: Int { rewards?.keys ?? 0 }
    public var place: Place { rewards?.place ?? .hills }
    public var coat: Coat { rewards?.coat ?? .forest }
    public var visitors: [Visitor] { Array(Visitor.allCases.prefix(rewards?.perfectWeeks ?? 0)) }

    /// Whether the last perfect week brought someone. After the third nobody is left.
    public var visitorIsNew: Bool { (1...Visitor.allCases.count).contains(rewards?.perfectWeeks ?? 0) }

    public func has(_ place: Place) -> Bool { place == .hills || rewards?.places.contains(place) == true }
    public func has(_ coat: Coat) -> Bool { coat == .forest || rewards?.coats.contains(coat) == true }

    /// Goes to a place, and pays for it the first time. False if there are not enough keys.
    @discardableResult
    public mutating func choose(_ place: Place, now: Date) -> Bool {
        var mine = rewards ?? Rewards()
        if !has(place) {
            guard mine.keys >= place.price else { return false }
            mine.keys -= place.price
            mine.places.append(place)
            note("Opened a new place: \(place.rawValue)", now: now)
        }
        mine.place = place
        rewards = mine
        return true
    }

    /// Puts a color on, and pays for it the first time. False if there are not enough keys.
    @discardableResult
    public mutating func choose(_ coat: Coat, now: Date) -> Bool {
        var mine = rewards ?? Rewards()
        if !has(coat) {
            guard mine.keys >= coat.price else { return false }
            mine.keys -= coat.price
            mine.coats.append(coat)
            note("Got a new color: \(coat.rawValue)", now: now)
        }
        mine.coat = coat
        rewards = mine
        return true
    }

    /// Turns the trees of earlier versions into experience, once.
    mutating func tradeTrees(now: Date) {
        let days = (tree?.days ?? 0) + (grove ?? []).map(\.days).reduce(0, +)
        tree = nil
        grove = nil
        guard days > 0 else { return }
        var mine = rewards ?? Rewards()
        mine.earn(days * Rules.experience(minutes: Rules.standardFreeMinutes))
        rewards = mine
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
        var mine = rewards ?? Rewards()
        // All seven days are worth ten.
        let earned = !good ? 0 : experience(for: week.challenge, goal: week.goal) * (week.isPerfect ? 4 : 1)
        mine.earn(earned)
        week.experience += earned
        if week.isPerfect { mine.perfectWeeks += 1 }
        self.week = week
        rewards = mine
        note(good ? "A good day, \(earned) XP" : "Not a good day, the challenge goes on", now: now)
        if week.isOver { note("Challenge over, \(week.goodDays) good days", now: now) }
    }
}
