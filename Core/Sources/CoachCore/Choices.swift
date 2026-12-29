import Foundation

/// What the person chose. Looser choices wait, so they cannot help in a weak moment.
public struct Choices: Codable, Equatable, Sendable {
    public internal(set) var userName = ""
    public internal(set) var keeperName = Rules.keeperNames[0]
    public var hasSounds = true
    /// The weakest of the three knocks that the app learned.
    var weakestKnock: Double?
    /// Earlier versions saved half of it instead.
    var knockLimit: Double?
    public internal(set) var night = Night.standard
    public internal(set) var freeMinutes = Rules.standardFreeMinutes
    /// Starts tomorrow.
    public internal(set) var nextNight: Night?
    public internal(set) var nextFreeMinutes: Int?
    var lastRaise: Date?
    /// The free time before it was lowered today. Until tomorrow, that can be undone.
    var loweredFrom: Int?
    /// The raise for tomorrow that the lowering cancelled. Undoing brings it back.
    var cancelledRaise: Int?

    /// How strong a knock must be, once the app has learned it.
    public var neededKnock: Double? {
        (weakestKnock ?? knockLimit.map { $0 * 2 }).map(KnockDetector.limit(forWeakest:))
    }

    /// Letters, digits, spaces and a few signs, so a name can be nothing else.
    public static func cleanName(_ text: String) -> String {
        let kept = text.filter { $0.isWhitespace || $0.isLetter || $0.isNumber || "'-.".contains($0) }
        let name = kept.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String(name.prefix(Rules.nameLimit)).trimmingCharacters(in: .whitespaces)
    }

    /// When more free time can be asked for again. Nil if it can be now.
    public func nextRaise(now: Date) -> Date? {
        guard let lastRaise else { return nil }
        let next = lastRaise.addingTimeInterval(Rules.raiseWait)
        // A longer wait than the rule means the clock was changed.
        return next > now && next.timeIntervalSince(now) <= Rules.raiseWait ? next : nil
    }

    /// The most that can be chosen now.
    public func mostFreeMinutes(now: Date) -> Int {
        nextRaise(now: now) == nil
            ? min(mostToday + Rules.freeStep, Rules.freeMinutes.upperBound) : mostToday
    }

    /// The most that counts at once: what it is, or was before it was lowered today.
    public var mostToday: Int { max(freeMinutes, loweredFrom ?? 0) }

    /// Whether today's lower choice can still be taken back.
    public var canUndo: Bool { mostToday > freeMinutes }
}

extension CoachState {
    public mutating func setUserName(_ name: String) { settings.userName = Choices.cleanName(name) }

    public mutating func setKeeperName(_ name: String) {
        let name = Choices.cleanName(name)
        settings.keeperName = name.isEmpty ? Rules.keeperNames[0] : name
    }

    /// Learns from three knocks how strong this person knocks.
    public mutating func learnKnock(_ strengths: [Double]) {
        guard strengths.count >= KnockDetector.needed, let weakest = strengths.min() else { return }
        settings.weakestKnock = weakest
    }

    public mutating func setSounds(_ on: Bool) { settings.hasSounds = on }

    /// Counts at once during the setup, and from tomorrow after it.
    public mutating func setNight(_ night: Night) {
        guard night.isAllowed else { return }
        if isSetUp {
            settings.nextNight = night == settings.night ? nil : night
        } else {
            settings.night = night
        }
    }

    /// Less counts at once. More comes tomorrow, one step at a time.
    public mutating func setFreeMinutes(_ minutes: Int, now: Date) {
        let minutes = min(max(minutes, Rules.freeMinutes.lowerBound), Rules.freeMinutes.upperBound)
        guard isSetUp, minutes > settings.mostToday else {
            if isSetUp { settings.loweredFrom = settings.mostToday }
            if minutes < settings.freeMinutes || !isSetUp {
                settings.cancelledRaise = settings.nextFreeMinutes ?? settings.cancelledRaise
                settings.nextFreeMinutes = nil
            } else if minutes == settings.mostToday, let raise = settings.cancelledRaise {
                settings.nextFreeMinutes = raise
                settings.cancelledRaise = nil
            }
            if isSetUp, minutes != settings.freeMinutes { note("Free time is now \(minutes) min", now: now) }
            settings.freeMinutes = minutes
            limitVisits(now: now)
            return
        }
        guard settings.nextRaise(now: now) == nil else { return }
        settings.nextFreeMinutes = min(minutes, settings.mostToday + Rules.freeStep)
        settings.lastRaise = now
        note("More free time from tomorrow: \(settings.nextFreeMinutes ?? 0) min", now: now)
    }

    public mutating func finishSetup(now: Moment) {
        guard !isSetUp else { return }
        forgetVisits()
        isSetUp = true
        today = DayRecord(number: now.day(settings.night), startedAt: now.date)
        note("Setup finished", now: now.date)
    }

    /// Called at the start of a new day.
    mutating func applyNextSettings() {
        if let night = settings.nextNight { settings.night = night }
        if let minutes = settings.nextFreeMinutes { settings.freeMinutes = minutes }
        settings.nextNight = nil
        settings.loweredFrom = nil
        settings.cancelledRaise = nil
        settings.nextFreeMinutes = nil
    }
}
