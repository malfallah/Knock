import Foundation

/// Tells a knock from a tap. A knock does two things at the same moment: it
/// touches the screen, and it jolts the phone. A soft tap does not jolt it, and
/// a phone that is only moved is not touched.
///
/// Times are seconds since the phone was started, strengths are in g.
public struct KnockDetector: Sendable {
    public static let needed = 3
    /// Before the app has learned how strong the person knocks.
    public static let standardLimit = 0.25
    /// Weaker than this is not a knock for anyone. Stronger is never asked for.
    static let limits = 0.2...0.8
    /// How much of the weakest knock is enough later. A firm touch must stay below it.
    static let share = 0.65
    /// Nobody knocks three times with the same strength. After the first knock was
    /// felt, this much of the limit is enough for the next ones.
    static let easing = 0.7
    /// The sensor may feel a knock a little before or after the screen does.
    static let before = 0.06
    static let after = 0.12

    public let limit: Double
    /// Waits for the whole jolt, to know how strong it was.
    public let learns: Bool
    /// One knock can touch the screen twice.
    let bounce: Double
    /// A longer pause than this starts the counting again.
    public let pause: Double
    public private(set) var count = 0

    private struct Jolt { let time, strength: Double }
    private var jolts: [Jolt] = []
    private var last: (x: Double, y: Double, z: Double)?
    private var waiting: [Double] = []
    private var feltUntil = -Double.infinity
    private var lastKnock: Double?

    public init(limit: Double = standardLimit, learns: Bool = false, bounce: Double = 0.09, pause: Double = 1.2) {
        self.limit = learns ? Self.limits.lowerBound : limit
        self.learns = learns
        self.bounce = bounce
        self.pause = pause
    }

    /// A little below the weakest knock that was learned.
    static func limit(forWeakest strength: Double) -> Double {
        min(max(strength * share, limits.lowerBound), limits.upperBound)
    }

    /// The screen was touched. Returns the strength if that completes a knock.
    public mutating func touch(at time: Double) -> Double? {
        if let lastKnock, time - lastKnock < bounce { return nil }
        // A knock can touch twice before its jolt is measured. The first one counts.
        if let last = waiting.last, time - last < Self.after { return check() }
        waiting.append(time)
        // Without a motion sensor nothing would ever clear them.
        if waiting.count > 6 { waiting.removeFirst() }
        return check()
    }

    /// What the motion sensor says, about 100 times a second. Only changes
    /// matter, so gravity and the way the phone is held do not.
    public mutating func moved(x: Double, y: Double, z: Double, at time: Double) -> Double? {
        if let last {
            let change = ((x - last.x) * (x - last.x) + (y - last.y) * (y - last.y) + (z - last.z) * (z - last.z)).squareRoot()
            jolts.append(Jolt(time: time, strength: change))
            jolts.removeAll { $0.time < time - 0.5 }
        }
        last = (x, y, z)
        feltUntil = time
        return check()
    }

    private mutating func check() -> Double? {
        guard let touch = waiting.first else { return nil }
        // Touches and motion can arrive late, so the clock of the motion decides.
        let isOver = feltUntil >= touch + Self.after
        let strongest = jolts.filter { $0.time >= touch - Self.before && $0.time <= touch + Self.after }.map(\.strength).max() ?? 0
        let goesOn = lastKnock.map { touch - $0 <= pause } == true
        let enough = goesOn ? max(limit * Self.easing, Self.limits.lowerBound) : limit
        if strongest >= enough, isOver || !learns {
            waiting.removeFirst()
            count = goesOn ? count + 1 : 1
            lastKnock = touch
            return strongest
        }
        if isOver { waiting.removeFirst() }
        return nil
    }
}
