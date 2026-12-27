import Foundation

/// A time limited permission to use the gated apps.
public struct Pass: Codable, Equatable, Sendable {
    public let start: Date
    public let end: Date

    public func isRunning(at now: Date) -> Bool {
        start <= now && now < end
    }
}

public struct LogEntry: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let date: Date
    public let text: String
}

/// Everything the test app remembers. Pure logic: every call is told the time.
public struct ProbeState: Codable, Equatable, Sendable {
    /// A gated app that was opened with a pass and has not been closed yet.
    struct Visit: Codable, Equatable, Sendable {
        let passEnd: Date
    }

    /// A reaction slower than this was probably the person opening our app by hand.
    static let frontTimeLimit: TimeInterval = 3
    /// The same app opening again within this time is one opening reported twice.
    static let doubleReportLimit: TimeInterval = 1
    static let logLimit = 300

    public let createdAt: Date
    public private(set) var pass: Pass?
    /// The app that was stopped at the gate last, if Shortcuts told us which.
    public private(set) var waitingApp: GatedApp?
    /// How often the gate was closed when a gated app opened.
    public private(set) var gateCount = 0
    /// How often our app then came to the front in time.
    public private(set) var frontCount = 0
    /// Newest first.
    public private(set) var log: [LogEntry] = []

    private var visits: [String: Visit] = [:]
    private var frontRequestedAt: Date?
    private var lastOpening: Opening?

    private struct Opening: Codable, Equatable, Sendable {
        let app: String
        let date: Date
    }

    public init(now: Date) {
        createdAt = now
    }

    // MARK: Automations

    /// A gated app was opened. Returns true if our app must come to the front.
    public mutating func appOpened(_ shortcutText: String?, via route: String, now: Date) -> Bool {
        let key = Self.key(shortcutText)
        let isDouble = lastOpening.map {
            $0.app == key && (0..<Self.doubleReportLimit).contains(now.timeIntervalSince($0.date))
        } ?? false
        if isDouble {
            note("\(key) reported twice, counted once (\(route))", now: now)
        } else {
            lastOpening = Opening(app: key, date: now)
        }
        if !isDouble, visits.removeValue(forKey: key) != nil {
            note("\(key) opened again, but its last closing was never reported", now: now)
        }
        if let pass, pass.isRunning(at: now) {
            visits[key] = Visit(passEnd: pass.end)
            if !isDouble { note("\(key) opened, pass running, stayed out of the way (\(route))", now: now) }
            return false
        }
        if isDouble { return true }
        waitingApp = GatedApp(shortcutText: shortcutText)
        gateCount += 1
        frontRequestedAt = now
        note("\(key) opened, no pass, gate closed (\(route))", now: now)
        return true
    }

    /// A gated app was closed. Returns how long it was used past the end of its
    /// pass, or nil if it was never opened with a pass.
    @discardableResult
    public mutating func appClosed(_ shortcutText: String?, now: Date) -> TimeInterval? {
        let key = Self.key(shortcutText)
        guard let visit = visits.removeValue(forKey: key) else {
            note("\(key) closed, no opening with a pass on record", now: now)
            return nil
        }
        let over = max(0, now.timeIntervalSince(visit.passEnd))
        note(
            over > 0
                ? "\(key) closed \(Self.seconds(over)) after the pass ended"
                : "\(key) closed in time",
            now: now
        )
        return over
    }

    /// Our app is now on screen.
    public mutating func cameToFront(now: Date) {
        guard let requested = frontRequestedAt else { return }
        frontRequestedAt = nil
        let delay = now.timeIntervalSince(requested)
        if (0...Self.frontTimeLimit).contains(delay) {
            frontCount += 1
            note("Our app came to the front \(Self.seconds(delay)) after the automation reached it", now: now)
        } else {
            note("Our app came to the front too late to count (\(Self.seconds(delay)))", now: now)
        }
    }

    /// iPhone refused to show our app. Opening it by hand later must not count.
    public mutating func frontRefused(_ reason: String, now: Date) {
        frontRequestedAt = nil
        note("iPhone refused to bring our app to the front: \(reason)", now: now)
    }

    // MARK: Pass

    public mutating func startPass(minutes: Int, now: Date) {
        pass = Pass(start: now, end: now.addingTimeInterval(TimeInterval(minutes * 60)))
        waitingApp = nil
        note("Pass started, \(minutes) min", now: now)
    }

    public mutating func endPass(now: Date) {
        guard pass != nil else { return }
        pass = nil
        note("Pass ended by hand", now: now)
    }

    // MARK: Log

    public mutating func note(_ text: String, now: Date) {
        log.insert(LogEntry(id: UUID(), date: now, text: text), at: 0)
        if log.count > Self.logLimit { log.removeLast(log.count - Self.logLimit) }
    }

    public mutating func resetCounts(now: Date) {
        gateCount = 0
        frontCount = 0
        frontRequestedAt = nil
        lastOpening = nil
        note("Counts set back to 0", now: now)
    }

    // MARK: Helpers

    /// Shows what Shortcuts really sent when it is not one of our apps.
    private static func key(_ shortcutText: String?) -> String {
        if let app = GatedApp(shortcutText: shortcutText) { return app.rawValue }
        let text = shortcutText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? "App with no name" : "Unknown app \"\(text.prefix(80))\""
    }

    private static func seconds(_ value: TimeInterval) -> String {
        String(format: "%.1f s", value)
    }
}
