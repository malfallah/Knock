/// The rules. Passes are the same for everyone; free time and bedtime are chosen.
public enum Rules {
    // MARK: Passes, for after the free time

    public static let passesPerDay = 3
    public static let longestPass = 10
    public static let waitBetweenPasses = 15
    /// After this many questions in a row the gatekeeper must decide.
    public static let questions = 2
    /// The most for a reason that was already used today, or after staying too
    /// long or saying something untrue.
    public static let shortPass = 5
    public static let emergencyMinutes = 5
    /// Seconds past the end that still count as leaving on time.
    public static let grace = 60.0

    // MARK: Free time

    public static let standardFreeMinutes = 120
    public static let freeMinutes = 15...480
    /// How long before the end the person is told, in seconds.
    static let freeNotice: Double = 300
    static let passNotice: Double = 60
    public static let freeStep = 15
    /// Adding more is slow on purpose: one step, from tomorrow, once a week.
    public static let raiseWait: Double = 7 * 86_400

    // MARK: Other

    public static let challengeDays = 7
    /// Experience for a level.
    public static let levelSize = 100
    /// Every so many levels, a key opens the gate to the next place.
    public static let gateLevels = 5
    /// The path ends here. Levels go on.
    public static let pathEnd = 40
    /// Whoever has more free time than this gets harder challenges.
    static let muchFreeTime = 240
    static let littleFreeTime = 60

    /// Experience for a good day. Half the screen time earns double.
    public static func experience(minutes: Int) -> Int { min(40, max(5, 2400 / max(1, minutes))) }
    /// Every so many levels, the gatekeeper asks for a little less free time.
    public static let lessEvery = 5
    static let lessMinutes = 15
    /// It never asks for less than this.
    static let leastAsked = 30
    /// What it gives for that: a whole level.
    public static let lessExperience = levelSize
    /// Coins for a level that was reached: 20 up to level 10, then 40, 60 and 80. A chest
    /// has five times as many, and the end of the path 500. Together that is 4,000. With the
    /// 780 for the experience on the way, it is the price of the whole wardrobe, to the last
    /// coin. After the end there is nothing left to buy, so no more coins come.
    public static func coins(level: Int) -> Int {
        if level < 2 || level > pathEnd { return 0 }
        if level == pathEnd { return 500 }
        return 20 * min(4, (level - 1) / 10 + 1) * (hasChest(level) ? 5 : 1)
    }
    public static func hasChest(_ level: Int) -> Bool { level > 1 && level % 5 == 3 || level == pathEnd }
    /// Coins for all the experience so far, one for five. They follow from it, so everyone
    /// has the same at the end of the path, whatever challenges it took to get there.
    static func coins(experience: Int) -> Int { min(experience, (pathEnd - 1) * levelSize) / 5 }
    public static let nameLimit = 15
    public static let keeperNames = ["Knox", "Future Self", "Porter", "Coach", "Olive"]
}

/// Bedtime, in minutes after midnight. The new day starts when it ends.
public struct Night: Codable, Equatable, Sendable {
    public var start: Int
    public var end: Int

    public static let standard = Night(start: 22 * 60 + 30, end: 6 * 60 + 30)

    public init(start: Int, end: Int) {
        self.start = start
        self.end = end
    }

    /// Minutes from start to end, also across midnight.
    public var length: Int { (end - start + 1440) % 1440 }
    public var isAllowed: Bool { (60...960).contains(length) }

    func contains(_ minute: Int) -> Bool {
        start < end ? (start..<end).contains(minute) : minute >= start || minute < end
    }
}
