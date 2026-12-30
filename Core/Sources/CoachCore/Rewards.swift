import Foundation

/// What can be tried for a week. A day only counts if the limits were kept too.
public enum Challenge: String, Codable, CaseIterable, Sendable {
    /// Less time in the apps than usual.
    case lighter
    /// At most one pass a day, or none.
    case fewer
    /// No app in the last time before bedtime.
    case evenings
    /// No app in the first time after the night.
    case mornings
}

/// A challenge as it is offered.
public struct Offer: Hashable, Sendable {
    public let challenge: Challenge
    public let isHard: Bool

    public init(_ challenge: Challenge, isHard: Bool) {
        self.challenge = challenge
        self.isHard = isHard
    }
}

/// What a challenge asks for. It depends on the free time: with much of it,
/// there is more to give up.
public struct Goal: Codable, Equatable, Sendable {
    /// The most minutes a day, for the lighter week.
    public let minutes: Int
    /// The most passes a day. None if it is hard.
    public let passes: Int
    /// Minutes without the apps before bedtime, or in the morning.
    public let evening: Int

    /// `usual` is the use of the last days, if enough of them are known.
    init(freeMinutes: Int, usual: Int?, isHard: Bool) {
        let isMuch = freeMinutes > Rules.muchFreeTime
        let share = (isMuch ? 70 : freeMinutes > Rules.littleFreeTime ? 80 : 90) - (isHard ? 20 : 0)
        // Half an hour is little enough, also for those who used less than that.
        let least = min(Rules.leastAsked, freeMinutes * share / 100 / 5 * 5)
        minutes = max(10, least, min(usual ?? freeMinutes, freeMinutes) * share / 100 / 5 * 5)
        passes = isHard ? 0 : 1
        evening = (isMuch ? 120 : 60) + (isHard ? 60 : 0)
    }
}

/// The challenge that is going on, or the last one.
public struct Week: Codable, Equatable, Sendable {
    public let challenge: Challenge
    public let goal: Goal
    /// Asks for more and brings half as much again. The screens never call it hard, they show other challenges.
    public let isHard: Bool
    /// What it earned so far.
    public internal(set) var experience = 0
    public internal(set) var coins = 0
    /// One for each day so far: whether it was good.
    public internal(set) var days: [Bool] = []
    /// The last day that was judged. A day never counts twice, whatever the clock does.
    var lastDay: Int
    var isSeen: Bool?
    /// Given up before the end.
    var wasLeft: Bool?

    public var goodDays: Int { days.count(where: \.self) }
    public var isOver: Bool { wasLeft == true || days.count >= Rules.challengeDays }
    public var isPerfect: Bool { goodDays >= Rules.challengeDays }
}

/// Something that a level brings. Levels are never lost, so gifts are not either.
public protocol Gift: Sendable {
    var level: Int { get }
}

/// What can be seen through the keyhole, in the order of the path.
public enum Place: String, Codable, CaseIterable, Gift {
    case hills, seaside, desert, snow, city, moon, mars, stars

    public var level: Int {
        max(1, (Self.allCases.firstIndex(of: self) ?? 0) * Rules.gateLevels)
    }
}

/// How rare a costume is. The finer ones need a high level and many coins.
public enum Rank: String, CaseIterable, Gift {
    case common, rare, epic, legendary, mythic

    public var level: Int {
        switch self {
        case .common: 1
        case .rare: 10
        case .epic: 20
        case .legendary: 30
        case .mythic: 40
        }
    }

    public var price: Int {
        switch self {
        case .common: 80
        case .rare: 180
        case .epic: 250
        case .legendary: 320
        case .mythic: 950
        }
    }

    public var costumes: [Costume] { Costume.allCases.filter { $0.rank == self } }
}

/// What the gatekeeper can wear.
public enum Costume: String, Codable, CaseIterable, Sendable {
    case explorer, chef, pirate, detective, diver
    case ninja, viking, knight, racer, robot
    case hero, wizard, samurai, vampire, pharaoh
    case sorcerer, astronaut, king, dragon
    case timekeeper

    public var rank: Rank {
        switch self {
        case .explorer, .chef, .pirate, .detective, .diver: .common
        case .ninja, .viking, .knight, .racer, .robot: .rare
        case .hero, .wizard, .samurai, .vampire, .pharaoh: .epic
        case .sorcerer, .astronaut, .king, .dragon: .legendary
        case .timekeeper: .mythic
        }
    }
}

/// A title for every ten levels, each in a finer metal. The last one is at the end of the path.
public enum Honor: String, Codable, CaseIterable, Gift {
    case bronze, silver, gold, diamond

    public var level: Int {
        switch self {
        case .bronze: 10
        case .silver: 20
        case .gold: 30
        case .diamond: 40
        }
    }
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
    /// The ones that were bought.
    var costumes: [Costume] = []
    /// Kept from earlier versions. All others follow from the experience.
    var coins = 0
    /// Nil in earlier versions, which saved the coins of challenges.
    var isExact: Bool? = true
    var spent = 0
    /// The last level at which less free time was offered and answered.
    var askedLevel = 0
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
    public var costumes: [Costume] { rewards?.costumes ?? [] }
    /// What is left to spend.
    public var coins: Int {
        (rewards?.coins ?? 0) - (rewards?.spent ?? 0) + Rules.coins(experience: experience) + (0...level).reduce(0) { $0 + Rules.coins(level: $1) }
    }
    public var title: Honor? { Honor.allCases.last(where: has) }
    /// The title that was earned since the path was seen last.
    public var newTitle: Honor? { title.flatMap { $0.level > seenLevel ? $0 : nil } }
    public var visitors: [Visitor] { Array(Visitor.allCases.prefix(rewards?.perfectWeeks ?? 0)) }
    /// Whether the last perfect week brought someone. After the third nobody is left.
    public var visitorIsNew: Bool { (1...Visitor.allCases.count).contains(rewards?.perfectWeeks ?? 0) }

    public func has(_ gift: some Gift) -> Bool { gift.level <= level }
    public func has(_ costume: Costume) -> Bool { costumes.contains(costume) }
    public func canBuy(_ costume: Costume) -> Bool {
        !has(costume) && has(costume.rank) && coins >= costume.rank.price
    }

    /// Buys it and puts it on.
    public mutating func buy(_ costume: Costume, now: Date) {
        guard canBuy(costume) else { return }
        changeRewards {
            $0.spent += costume.rank.price
            $0.costumes.append(costume)
            $0.costume = costume
        }
        // Nothing is left over from earlier versions when there is nothing left to buy.
        if costumes.count == Costume.allCases.count, coins > 0 { changeRewards { [coins] in $0.spent += coins } }
        note("Bought \(costume.rawValue) for \(costume.rank.price) coins", now: now)
    }

    public mutating func choose(_ place: Place) { if has(place) { changeRewards { $0.place = place } } }

    /// Nil takes it off.
    public mutating func choose(_ costume: Costume?) {
        if costume.map({ has($0) }) ?? true { changeRewards { $0.costume = costume } }
    }

    public mutating func seePath() { if seenLevel < level { changeRewards { [level] in $0.seenLevel = level } } }

    // MARK: A little less

    /// The free time that is offered now, or nil if it is not the moment for it.
    public var lessMinutes: Int? {
        let stop = level / Rules.lessEvery * Rules.lessEvery
        guard stop > rewards?.askedLevel ?? 0, settings.freeMinutes > Rules.leastAsked else { return nil }
        return max(Rules.leastAsked, settings.freeMinutes - Rules.lessMinutes)
    }

    /// Each time is asked once, whatever the answer is.
    public mutating func answerLess(_ isYes: Bool, now: Date) {
        guard let minutes = lessMinutes else { return }
        changeRewards { [level] in
            $0.askedLevel = level
            if isYes { $0.experience += Rules.lessExperience }
        }
        if isYes { setFreeMinutes(minutes, now: now) }
        note(isYes ? "Chose \(minutes) min of free time on the path" : "Kept the free time", now: now)
    }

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

    /// Earlier versions paid the coins of challenges on their own, so they are not counted twice.
    /// Nobody has less than before.
    mutating func countCoins() {
        guard let old = rewards, old.isExact != true else { return }
        changeRewards {
            $0.coins = max(0, old.coins - Rules.coins(experience: old.experience))
            $0.isExact = true
        }
    }

    // MARK: Challenge

    /// The result of the last week, until it was seen.
    public var finishedWeek: Week? { week.flatMap { $0.isOver && $0.isSeen != true ? $0 : nil } }
    public var runningWeek: Week? { week.flatMap { $0.isOver ? nil : $0 } }

    /// Ends the challenge early. What the days so far earned stays, only the extra
    /// for a perfect week is gone.
    /// One challenge a week: after leaving, the next one waits until the week would be over.
    public var daysUntilNextWeek: Int {
        guard let week, week.wasLeft == true else { return 0 }
        let end = week.lastDay + Rules.challengeDays - week.days.count
        return min(Rules.challengeDays, max(0, end + 1 - today.number))
    }

    /// Three to choose from, and others every week. Never two of a kind, never all of
    /// them gentle or all of them demanding. The one that brings the least comes first.
    public var offers: [Offer] {
        let turn = max(0, today.number) / Rules.challengeDays
        let left = Challenge.allCases.indices.filter { $0 != turn % Challenge.allCases.count }
        let demanding = [1, 2, 4, 3, 5, 6][turn % 6]
        return zip(0..., left).map { i, kind in
            Offer(Challenge.allCases[kind], isHard: demanding & (1 << i) != 0)
        }
        .sorted { worth($0) < worth($1) }
    }

    private func worth(_ offer: Offer) -> Int {
        experience(for: offer.challenge, goal: nextGoal(isHard: offer.isHard), isHard: offer.isHard)
    }

    public mutating func leaveWeek(now: Moment) {
        advance(to: now)
        guard runningWeek != nil else { return }
        week?.wasLeft = true
        week?.isSeen = true
        note("Challenge left", now: now.date)
    }

    public mutating func seeResult() { if week?.isOver == true { week?.isSeen = true } }

    /// What the next challenge would ask for.
    public func nextGoal(isHard: Bool) -> Goal {
        let known = recentMinutes ?? []
        return Goal(
            freeMinutes: settings.freeMinutes, usual: known.count >= 3 ? known.reduce(0, +) / known.count : nil,
            isHard: isHard
        )
    }

    /// Experience for a good day of this challenge. Free time that was lowered
    /// today still counts as it was.
    public func experience(for challenge: Challenge, goal: Goal, isHard: Bool) -> Int {
        let usual = Rules.experience(minutes: challenge == .lighter ? min(goal.minutes, settings.mostToday) : settings.mostToday)
        return isHard ? usual * 3 / 2 : usual
    }

    /// Good days that a perfect week is worth: the last one counts four times.
    public static var fullWeek: Int { Rules.challengeDays + 3 }

    /// The coins that come with more experience, besides those of a new level.
    public func coins(for more: Int) -> Int {
        Rules.coins(experience: experience + more) - Rules.coins(experience: experience)
    }

    public mutating func startWeek(_ challenge: Challenge, isHard: Bool = false, now: Moment) {
        advance(to: now)
        guard isSetUp, runningWeek == nil, daysUntilNextWeek == 0 else { return }
        let day = today.number
        var new = Week(challenge: challenge, goal: nextGoal(isHard: isHard), isHard: isHard, lastDay: day)
        // A day that is lost already is not a fair start, so tomorrow is the first one.
        // The day the last week ended with was counted by it.
        if isGood(new, at: now.date), day > (week?.lastDay ?? .min) { new.lastDay = day - 1 }
        week = new
        note("Challenge started: \(challenge.rawValue)\(isHard ? ", hard" : "")", now: now.date)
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
        case .mornings: (today.firstOpening ?? .max) >= week.goal.evening
        }
    }

    /// The challenge that can still be broken today. A day that is lost has nothing to protect.
    private func challengeAtRisk(_ now: Date) -> Week? {
        runningWeek.flatMap { today.number > $0.lastDay && isGood($0, at: now) ? $0 : nil }
    }

    /// Seconds until an open app breaks the challenge. Nil if it does not.
    func challengeLimit(at now: Moment) -> TimeInterval? {
        guard let week = challengeAtRisk(now.date) else { return nil }
        let quiet = TimeInterval(week.goal.evening * 60)
        switch week.challenge {
        case .lighter: return max(0, Double(week.goal.minutes * 60) - usedSeconds(at: now.date))
        case .evenings:
            return max(0, now.next(minuteOfDay: settings.night.start).timeIntervalSince(now.date) - quiet)
        case .mornings:
            return now.date.timeIntervalSince(now.last(minuteOfDay: settings.night.end)) < quiet ? 0 : nil
        case .fewer: return nil
        }
    }

    func challengeForbidsPass(at now: Date) -> Bool {
        guard let week = challengeAtRisk(now), week.challenge == .fewer else { return false }
        return today.normalPasses.count >= week.goal.passes
    }

    /// What the running challenge can still bring.
    public var stake: (experience: Int, coins: Int) {
        guard let week = runningWeek else { return (0, 0) }
        let left = Rules.challengeDays - week.days.count
        let days = week.goodDays == week.days.count ? left + Self.fullWeek - Rules.challengeDays : left
        let all = experience(for: week.challenge, goal: week.goal, isHard: week.isHard) * days
        return (all, coins(for: all))
    }

    /// Closes the books on one day. A day without our app has nothing against it.
    mutating func judge(_ day: Int, isToday: Bool, now: Date) {
        guard var week, !week.isOver, day > week.lastDay else { return }
        let good = isToday ? isGood(week, at: now) : true
        week.lastDay = day
        week.days.append(good)
        // All seven days are worth ten.
        let times = !good ? 0 : week.isPerfect ? 4 : 1
        let earned = experience(for: week.challenge, goal: week.goal, isHard: week.isHard) * times
        let coins = coins(for: earned)
        week.experience += earned
        week.coins += coins
        self.week = week
        changeRewards {
            $0.experience += earned
            if week.isPerfect { $0.perfectWeeks += 1 }
        }
        note(good ? "A good day, \(earned) XP, \(coins) coins" : "Not a good day, the challenge goes on", now: now)
        if week.isOver { note("Challenge over, \(week.goodDays) good days", now: now) }
    }
}
