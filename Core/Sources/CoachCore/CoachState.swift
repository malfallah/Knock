import Foundation

/// Whether a pass is possible right now.
public enum Gate: Equatable, Sendable {
    case running(Pass)
    case open(maxMinutes: Int)
    case waiting(until: Date)
    /// Nothing left today.
    case done(until: Date)
    case bedtime(until: Date)
}

/// Everything the app remembers. Pure logic: every call is told the time.
public struct CoachState: Codable, Equatable, Sendable {
    /// A gated app that was opened with a pass and has not been closed yet.
    public struct Visit: Codable, Equatable, Sendable {
        public let passID: UUID
        public let passEnd: Date
        /// Tells two visits during one pass apart.
        let openedAt: Date
    }

    /// A pass the gatekeeper allowed, waiting for the lock to open.
    public struct Grant: Codable, Equatable, Sendable {
        public let app: GatedApp
        public let minutes: Int
        public let isEmergency: Bool
        let date: Date
    }

    /// A reaction slower than this was probably the person opening our app by hand.
    static let frontTimeLimit: TimeInterval = 3
    /// The same app opening again within this time is one opening reported twice.
    static let doubleReportLimit: TimeInterval = 1
    /// Nobody leaves an app this soon after opening it. Such a report means that
    /// the closing automation also runs when an app is opened.
    static let shortestVisit: TimeInterval = 2
    static let grantTimeLimit: TimeInterval = 120
    static let clockCorrection: TimeInterval = 300
    static let logLimit = 300

    public let createdAt: Date
    public private(set) var apps: [GatedApp] = Array(GatedApp.popular.prefix(3))
    /// The last pass. It may be over.
    public private(set) var pass: Pass?
    public private(set) var tree: Tree?
    public private(set) var grove: [GrownTree] = []
    /// How many trees of the grove were celebrated already.
    public private(set) var celebrated = 0
    /// Newest first.
    public private(set) var log: [LogEntry] = []

    /// The app that was stopped at the gate last, if Shortcuts told us which.
    public private(set) var waitingApp: GatedApp?
    /// How often the gate was closed when a gated app opened.
    public private(set) var gateCount = 0
    /// How often our app then came to the front in time.
    public private(set) var frontCount = 0
    /// Whether each automation has ever run.
    public private(set) var hasSeenOpening = false
    public private(set) var hasSeenClosing = false

    /// Only used with a real lock: true from unlocking until locking again.
    public private(set) var isUnlocked = false
    public private(set) var grant: Grant?

    var today: DayRecord
    private var visits: [String: Visit] = [:]
    private var usedPassID: UUID?
    private var frontRequestedAt: Date?
    private var lastOpening: Opening?

    private struct Opening: Codable, Equatable, Sendable {
        let app: String
        let date: Date
    }

    public init(now: Moment) {
        createdAt = now.date
        today = DayRecord(number: now.day)
    }

    // MARK: Day

    /// Starts a new day when it is time, and lets the tree grow for the days before.
    public mutating func advance(to now: Moment) {
        let day = now.day
        guard day != today.number else { return }
        // The clock went back. What was used today stays used.
        guard day > today.number else {
            today.number = day
            return
        }
        // Days without our app have no broken pass, so they count as kept.
        for past in today.number..<day {
            judge(past, kept: past > today.number || today.wasKept, now: now.date)
        }
        today = DayRecord(number: day)
    }

    private mutating func judge(_ day: Int, kept: Bool, now: Date) {
        guard var tree, day > tree.lastDay else { return }
        tree.lastDay = day
        if kept { tree.kept += 1 }
        note(kept ? "Day kept, the tree grew" : "Day missed, the tree waits", now: now)
        if tree.kept >= tree.goal {
            grove.append(GrownTree(id: UUID(), goal: tree.goal, date: now))
            self.tree = nil
        } else {
            self.tree = tree
        }
    }

    // MARK: Rules

    public var passesLeft: Int { max(0, Rules.passesPerDay - today.normalPasses.count) }
    public var minutesLeft: Int { max(0, Rules.minutesPerDay - today.minutesUsed) }
    public var hasEmergencyPass: Bool { !today.usedEmergency }
    /// False once a pass today ran over or the emergency pass was used.
    public var isTodayKept: Bool { today.wasKept }
    public var overstayedToday: Bool { today.overstayed }

    public func gate(at now: Moment) -> Gate {
        if let pass, pass.isRunning(at: now.date) { return .running(pass) }
        if now.isBedtime { return .bedtime(until: now.nextMorning) }
        guard passesLeft > 0, minutesLeft > 0 else { return .done(until: now.nextMorning) }

        let bedtime = now.next(minuteOfDay: Rules.bedtimeStart)
        if let last = today.normalPasses.map(\.end).max() {
            let wait = TimeInterval(Rules.waitBetweenPasses * 60)
            let next = last.addingTimeInterval(wait)
            // iPhone corrects its clock by a little now and then, and the wait still
            // holds. A much longer wait means the clock was changed. Ignore it.
            if next > now.date, next.timeIntervalSince(now.date) <= wait + Self.clockCorrection {
                return next < bedtime ? .waiting(until: next) : .done(until: now.nextMorning)
            }
        }
        let untilBedtime = Int(bedtime.timeIntervalSince(now.date) / 60)
        let most = min(Rules.longestPass, minutesLeft, untilBedtime)
        return most > 0 ? .open(maxMinutes: most) : .bedtime(until: now.nextMorning)
    }

    // MARK: Pass

    /// Starts a pass if the rules allow it right now. The rules always win, so
    /// the pass can be shorter than asked.
    @discardableResult
    public mutating func startPass(
        for app: GatedApp, minutes: Int, isEmergency: Bool = false, now: Moment
    ) -> Pass? {
        advance(to: now)
        let allowed: Int
        switch gate(at: now) {
        case .running:
            return nil
        case .open(let most) where !isEmergency:
            allowed = min(max(1, minutes), most)
        default:
            guard isEmergency, hasEmergencyPass else { return nil }
            allowed = Rules.emergencyMinutes
        }
        let pass = Pass(
            id: UUID(), app: app.name, start: now.date,
            end: now.date.addingTimeInterval(TimeInterval(allowed * 60)), isEmergency: isEmergency
        )
        self.pass = pass
        today.passes.append(pass)
        // The person is in our app, so any earlier visit is over.
        visits = [:]
        if !isEmergency, today.checkIns.last?.decision == .allowed, today.checkIns.last?.passID == nil {
            today.checkIns[today.checkIns.count - 1].passID = pass.id
        }
        waitingApp = nil
        note("\(isEmergency ? "Emergency pass" : "Pass") for \(app.name), \(allowed) min", now: now.date)
        return pass
    }

    /// Ends the running pass now. Only the minutes used so far count.
    public mutating func finishPass(now: Date) {
        guard var pass, pass.isRunning(at: now) else { return }
        pass.end = now
        update(pass)
        note("Pass finished early", now: now)
    }

    /// Takes a pass back that could not be used, because the app did not open.
    public mutating func cancelPass(now: Date) {
        guard let pass, pass.isRunning(at: now) else { return }
        today.passes.removeAll { $0.id == pass.id }
        for i in today.checkIns.indices where today.checkIns[i].passID == pass.id {
            today.checkIns[i].passID = nil
        }
        self.pass = nil
        note("Pass taken back", now: now)
    }

    private mutating func update(_ changed: Pass) {
        if pass?.id == changed.id { pass = changed }
        if let i = today.passes.firstIndex(where: { $0.id == changed.id }) { today.passes[i] = changed }
    }

    // MARK: Lock

    /// Remembers what was allowed while the lock opens, which takes a trip to Shortcuts.
    public mutating func setGrant(_ app: GatedApp, minutes: Int, isEmergency: Bool, now: Date) {
        grant = Grant(app: app, minutes: minutes, isEmergency: isEmergency, date: now)
    }

    /// The grant, if it is still fresh. It can be used once.
    public mutating func takeGrant(now: Date) -> Grant? {
        defer { grant = nil }
        guard let grant, (0...Self.grantTimeLimit).contains(now.timeIntervalSince(grant.date)) else { return nil }
        return grant
    }

    public mutating func setUnlocked(_ unlocked: Bool, now: Date) {
        guard unlocked != isUnlocked else { return }
        isUnlocked = unlocked
        note(unlocked ? "Lock opened" : "Lock closed", now: now)
    }

    /// The lock closed by itself at the end of the pass, so nobody could stay.
    public mutating func lockedAtEnd(now: Date) {
        visits = visits.filter { $0.value.passEnd > now }
        setUnlocked(false, now: now)
    }

    // MARK: Check ins

    public var checkIns: [CheckInRecord] { today.checkIns }

    /// The pass that came out of a check in.
    public func pass(for checkIn: CheckInRecord) -> Pass? {
        today.passes.first { $0.id == checkIn.passID }
    }

    /// Saves a check in after every answer, so closing the app hides nothing.
    public mutating func remember(_ checkIn: CheckInRecord, now: Moment) {
        advance(to: now)
        today.checkIns.removeAll { $0.id == checkIn.id }
        today.checkIns.append(checkIn)
        note("Check in for \(checkIn.app): \(checkIn.decision.rawValue)", now: now.date)
    }

    // MARK: Tree

    public mutating func plant(goal: Int, now: Moment) {
        advance(to: now)
        guard tree == nil, Rules.challenges.contains(goal) else { return }
        tree = Tree(goal: goal, lastDay: now.day - 1)
        note("Planted a tree for \(goal) days", now: now.date)
    }

    public mutating func celebrate() { celebrated = grove.count }

    // MARK: Apps

    /// The list is for asking and opening. The gate itself does not depend on
    /// it: it stops every app that Shortcuts reports.
    public mutating func addApp(_ app: GatedApp) {
        guard !apps.contains(where: { $0.id == app.id }) else { return }
        apps.append(app)
    }

    public mutating func removeApp(_ app: GatedApp) {
        apps.removeAll { $0.id == app.id }
        if waitingApp?.id == app.id { waitingApp = nil }
    }

    public func app(of pass: Pass) -> GatedApp? {
        app(for: pass.app)
    }

    /// Finds the app from what a Shortcuts automation sent: a typed name, or
    /// whatever text Shortcuts makes from its own input (a name or a bundle ID).
    private func app(for shortcutText: String?) -> GatedApp? {
        guard let text = shortcutText else { return nil }
        return apps.first { $0.matches(text) } ?? GatedApp(named: text)
    }

    private func key(_ shortcutText: String?) -> String {
        app(for: shortcutText)?.name ?? "App with no name"
    }

    // MARK: Automations

    /// A gated app was opened. Returns true if our app must come to the front.
    public mutating func appOpened(_ shortcutText: String?, via route: String, now: Moment) -> Bool {
        advance(to: now)
        hasSeenOpening = true
        let app = app(for: shortcutText)
        let key = key(shortcutText)
        // An app picked in Shortcuts shows up in the list by itself.
        if let app { addApp(app) }

        let isDouble = lastOpening.map {
            $0.app == key && (0..<Self.doubleReportLimit).contains(now.date.timeIntervalSince($0.date))
        } ?? false
        if isDouble {
            note("\(key) reported twice, counted once (\(route))", now: now.date)
        } else {
            lastOpening = Opening(app: key, date: now.date)
            if visits.removeValue(forKey: key) != nil {
                note("\(key) opened again, but its last closing was never reported", now: now.date)
            }
        }
        if let pass, pass.isRunning(at: now.date) {
            usedPassID = pass.id
            visits[key] = Visit(passID: pass.id, passEnd: pass.end, openedAt: now.date)
            if !isDouble {
                note("\(key) opened, pass running, stayed out of the way (\(route))", now: now.date)
            }
            return false
        }
        if isDouble { return true }
        waitingApp = app
        gateCount += 1
        frontRequestedAt = now.date
        note("\(key) opened, no pass, gate closed (\(route))", now: now.date)
        return true
    }

    /// A gated app was closed. Returns how long it was used past the end of its
    /// pass, or nil if it was never opened with a pass.
    @discardableResult
    public mutating func appClosed(_ shortcutText: String?, now: Moment) -> TimeInterval? {
        advance(to: now)
        let key = key(shortcutText)
        if let visit = visits[key], visit.passEnd > now.date,
            (0..<Self.shortestVisit).contains(now.date.timeIntervalSince(visit.openedAt)) {
            // Believing it would take back the alarm while the person is still inside.
            note("\(key) reported closed right after opening, ignored. Is the closing automation set to Is Closed only?", now: now.date)
            return nil
        }
        hasSeenClosing = true
        guard let visit = visits.removeValue(forKey: key) else {
            note("\(key) closed, no opening with a pass on record", now: now.date)
            return nil
        }
        return leave(visit, key: key, now: now.date)
    }

    private mutating func leave(_ visit: Visit, key: String, now: Date) -> TimeInterval {
        let over = max(0, now.timeIntervalSince(visit.passEnd))
        if var pass = today.passes.first(where: { $0.id == visit.passID }) {
            pass.over = max(pass.over, over)
            update(pass)
        } else if over > Rules.grace {
            // The pass belongs to a day that is already over.
            today.hadLateLeave = true
        }
        note(over > 0 ? "\(key) closed \(Self.seconds(over)) after the pass ended" : "\(key) closed in time", now: now)
        return over
    }

    /// The visit to this app that is still going on, if it was opened with a pass.
    public func openVisit(_ shortcutText: String?) -> Visit? {
        visits[key(shortcutText)]
    }

    /// When the person must be told that time is up: the end of the pass for an
    /// app that is open now, or of a pass that was just started and not used yet.
    public func signalTime(now: Date) -> Date? {
        if let latest = visits.values.map(\.passEnd).max() { return latest }
        guard let pass, pass.isRunning(at: now), usedPassID != pass.id else { return nil }
        return pass.end
    }

    /// Our app is now on screen, so no gated app is.
    public mutating func cameToFront(now: Moment) {
        advance(to: now)
        // A late visit stays open: its closing report arrives in a moment and
        // says how late it was.
        visits = visits.filter { $0.value.passEnd <= now.date }
        guard let requested = frontRequestedAt else { return }
        frontRequestedAt = nil
        let delay = now.date.timeIntervalSince(requested)
        if (0...Self.frontTimeLimit).contains(delay) {
            frontCount += 1
            note("Our app came to the front \(Self.seconds(delay)) after the automation reached it", now: now.date)
        } else {
            note("Our app came to the front too late to count (\(Self.seconds(delay)))", now: now.date)
        }
    }

    /// iPhone refused to show our app. Opening it by hand later must not count.
    public mutating func frontRefused(_ reason: String, now: Date) {
        frontRequestedAt = nil
        note("iPhone refused to bring our app to the front: \(reason)", now: now)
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

    private static func seconds(_ value: TimeInterval) -> String {
        String(format: "%.1f s", value)
    }
}
