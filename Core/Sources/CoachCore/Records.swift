import Foundation

/// A time limited permission to use the gated apps.
public struct Pass: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let app: String
    public let start: Date
    /// Moves forward when the pass is finished early.
    public internal(set) var end: Date
    public let isEmergency: Bool
    /// Seconds in the app after the end. The longest of all visits.
    public internal(set) var over: TimeInterval = 0

    public func isRunning(at now: Date) -> Bool {
        start <= now && now < end
    }

    public var minutes: Int {
        max(1, Int((end.timeIntervalSince(start) / 60).rounded(.up)))
    }

    public var wasKept: Bool { over <= Rules.grace && !isEmergency }
}

/// One conversation with the gatekeeper, as the app remembers it for the day.
public struct CheckInRecord: Codable, Equatable, Sendable, Identifiable {
    public enum Decision: String, Codable, Sendable { case allowed, denied, unfinished }

    /// The conversation it came from.
    public let id: UUID
    public let date: Date
    public let app: String
    public let reasons: [String]
    public let decision: Decision
    public let minutes: Int
    /// The pass that came out of it, once the door was opened.
    public internal(set) var passID: UUID?

    public init(
        id: UUID = UUID(), date: Date, app: String, reasons: [String], decision: Decision, minutes: Int = 0
    ) {
        self.id = id
        self.date = date
        self.app = app
        self.reasons = reasons
        self.decision = decision
        self.minutes = minutes
    }
}

/// Everything about one day. Wiped when the night ends.
struct DayRecord: Codable, Equatable, Sendable {
    var number: Int
    var startedAt: Date?
    /// A new bedtime started with this day.
    var hasNewNight: Bool?
    var passes: [Pass] = []
    var checkIns: [CheckInRecord] = []
    /// Free time that was used, in seconds.
    var freeUsed: TimeInterval = 0
    /// Visits to each app, with or without a pass.
    var uses: [String: Use] = [:]
    /// A closing was never reported.
    var hasGaps: Bool?
    /// Apps that were left without a report so far, and when.
    var unreported: [String: Date]?
    /// Someone stayed past the end of the free time.
    var stayedPastFree = false
    /// Someone stayed in an app overnight, past a pass of the day before.
    var hadLateLeave = false

    struct Use: Codable, Equatable, Sendable {
        var visits = 0
        var seconds: TimeInterval = 0
    }

    var normalPasses: [Pass] { passes.filter { !$0.isEmergency } }
    var usedEmergency: Bool { passes.contains(where: \.isEmergency) }
    var overstayed: Bool { stayedPastFree || passes.contains { $0.over > Rules.grace } }
    var wasKept: Bool { !hadLateLeave && !stayedPastFree && passes.allSatisfy(\.wasKept) }
}

/// A challenge that is still growing.
public struct Tree: Codable, Equatable, Sendable {
    public let goal: Int
    public internal(set) var kept = 0
    /// The last day that was judged. A day never counts twice, whatever the clock does.
    var lastDay: Int

    /// The share of the tree that is grown, from 0 to 1.
    public var growth: Double { Double(kept) / Double(goal) }
}

/// A finished challenge. It stays in the grove.
public struct GrownTree: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let goal: Int
    public let date: Date
}

public struct LogEntry: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let date: Date
    public let text: String
}
