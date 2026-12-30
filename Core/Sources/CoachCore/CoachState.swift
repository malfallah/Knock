import Foundation

/// Whether a pass is possible right now.
public enum Gate: Equatable, Sendable {
    case running(Pass)
    /// Free time is left, in seconds. No gatekeeper needed.
    case free(TimeInterval)
    case open(maxMinutes: Int)
    case waiting(until: Date)
    /// Nothing left today.
    case done(until: Date)
    case bedtime(until: Date)
    /// The rules would allow it, but it would break the challenge.
    case held(until: Date)
}

/// Everything the app remembers. Pure logic: every call is told the time.
/// Anything added later must be optional, or data saved before cannot be read.
public struct CoachState: Codable, Equatable, Sendable {
    /// A gated app that was let through and has not been closed yet.
    public struct Visit: Codable, Equatable, Sendable {
        /// Nil for free time.
        public let passID: UUID?
        public internal(set) var end: Date
        /// Where counting starts: the opening, or the start of a new day.
        var openedAt: Date
        /// The phone was found locked after the end. Time after that is not use.
        var lockedAt: Date?
        /// When the phone was unlocked again. Nobody could leave before that.
        var unlockedAt: Date?
        /// Our app is on screen, so the person is out. Only the report is missing.
        var isOut: Bool?
        /// The time ended on a locked phone. When to look again, and how often that was done.
        var nextCheck: Date?
        var lockedChecks: Int?
        /// A closing was reported right after the opening.
        var hadQuickClosing = false

        func used(until now: Date) -> TimeInterval { max(0, min(now, end).timeIntervalSince(openedAt)) }
    }

    /// A reaction slower than this was probably the person opening our app by hand.
    static let frontTimeLimit: TimeInterval = 3
    /// The same app opening again within this time is one opening reported twice.
    static let doubleReportLimit: TimeInterval = 1
    /// Nobody leaves an app this soon after opening it. Such a report means that
    /// the closing automation also runs when an app is opened.
    static let shortestVisit: TimeInterval = 2
    /// A closing report comes at most this long after another app is on screen.
    static let reportDelay: TimeInterval = 10
    static let clockCorrection: TimeInterval = 300
    /// A night that ends sooner after the start of a day does not start another.
    static let shortestDay: TimeInterval = 8 * 3600
    /// How soon to look again after the time ended on a locked phone. Doubles every time.
    static let firstCheck: TimeInterval = 5 * 60
    /// An alarm this long after the automation ran does not mean that it is off.
    static let noticeMemory: TimeInterval = 10 * 60
    static let longestCheck: TimeInterval = 2 * 3600
    static let logLimit = 300
    /// Less free time than this is not worth opening an app for.
    static let leastFree: TimeInterval = 20
    /// An unanswered signal is kept this long after the end.
    static let signalTail: TimeInterval = 15

    public let createdAt: Date
    public internal(set) var settings = Choices()
    public internal(set) var isSetUp = false
    public private(set) var apps: [GatedApp] = Array(GatedApp.popular.prefix(3))
    /// The last pass. It may be over.
    public private(set) var pass: Pass?
    var week: Week?
    var rewards: Rewards?
    /// Minutes in the apps on the last days, for the challenge.
    var recentMinutes: [Int]?
    /// Only in data of earlier versions.
    var tree: OldTree?
    var grove: [OldTree]?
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
    public private(set) var hasSeenNotice: Bool?
    private var lastNotice: Date?
    /// How often the time was up with a gated app still open.
    public private(set) var timeUpCount: Int?

    /// The closing automation also runs at the moment of opening, so it is set up wrong.
    public private(set) var isClosingWrong = false

    var today: DayRecord
    private var visits: [String: Visit] = [:]
    /// The pass that was used or answered, so its signal is no longer needed.
    private var usedPassID: UUID?
    private var frontRequestedAt: Date?
    private var lastOpening: Opening?

    private struct Opening: Codable, Equatable, Sendable {
        let app: String
        let date: Date
        var closedAtOnce = false
    }

    public init(now: Moment) {
        createdAt = now.date
        today = DayRecord(number: now.day(.standard), startedAt: now.date)
    }

    /// The first version of the app saved other things too. The apps and the
    /// trees come along; the new choices are made in the setup.
    public init?(firstVersion data: Data, now: Moment) {
        struct Old: Decodable {
            let apps: [GatedApp]
            let tree: OldTree?
            let grove: [OldTree]
            let celebrated: Int
            /// Only newer versions have it, and those must not lose it.
            let settings: Choices?
        }
        guard let old = try? JSONDecoder().decode(Old.self, from: data), old.settings == nil else { return nil }
        self.init(now: now)
        apps = old.apps
        tree = old.tree
        grove = old.grove
        tradeTrees(now: now.date)
    }

    /// A day on which the free time is already used up. For tests and the walkthrough.
    /// `visit` is the minutes of it that went into Instagram.
    public static func afterFreeTime(now: Moment, visit: Int = 0) -> CoachState {
        var state = CoachState(now: now)
        state.finishSetup(now: now)
        state.today.freeUsed = Double(state.settings.freeMinutes * 60)
        if visit > 0 { state.today.uses["Instagram"] = .init(visits: 2, seconds: Double(visit * 60)) }
        return state
    }

    // MARK: Day

    /// Starts a new day when it is time, and counts the days before for the challenge.
    public mutating func advance(to now: Moment) {
        countCoins()
        if tree != nil || grove != nil { tradeTrees(now: now.date) }
        let day = now.day(settings.night)
        guard startsNewDay(now) else {
            // The clock or the bedtime moved a little: this day was started already,
            // and it does not start twice. Much further back, the clock was wrong before.
            if day < today.number - 1 {
                today.number = day
                today.startedAt = now.date
            } else if day > today.number {
                // Only the new bedtime moved the number. It is still the same day.
                today.number = day
            }
            return
        }
        for past in today.number..<max(day, today.number + 1) {
            judge(past, isToday: past == today.number, now: now.date)
        }
        if isSetUp { recentMinutes = Array(((recentMinutes ?? []) + [usedMinutes(at: now.date)]).suffix(7)) }
        today = DayRecord(number: day, startedAt: now.date, hasNewNight: settings.nextNight == nil ? nil : true)
        // Someone may still be inside since yesterday. Only the lateness counts today.
        visits = visits.filter { $0.value.isOut != true }
        for key in visits.keys { visits[key]?.openedAt = now.date }
        applyNextSettings()
    }

    /// For the screens: changes when a new day starts.
    public func day(at now: Moment) -> Int { now.day(settings.night) }

    /// The number of the day says it. After a flight it can stay the same, and then
    /// a whole night since the start of the day says it. A new bedtime is not a
    /// flight: it must not be a way to get two days in one.
    private func startsNewDay(_ now: Moment) -> Bool {
        if now.day(settings.night) > today.number {
            guard today.hasNewNight == true, let start = today.startedAt else { return true }
            return !(0..<Self.shortestDay).contains(now.date.timeIntervalSince(start))
        }
        guard let start = today.startedAt, isSetUp, today.hasNewNight != true else { return false }
        let morning = now.last(minuteOfDay: settings.night.end)
        let evening = Moment(morning, calendar: now.calendar).last(minuteOfDay: settings.night.start)
        return evening >= start && morning.timeIntervalSince(start) >= Self.shortestDay
    }

    /// When the next day starts.
    private func nextMorning(_ now: Moment) -> Date {
        let morning = now.next(minuteOfDay: settings.night.end)
        let next = Moment(morning, calendar: now.calendar)
        return opening(startsNewDay(next) ? morning : next.next(minuteOfDay: settings.night.end), now)
    }

    /// The night ends at this time. A new bedtime that starts then can last longer.
    private func opening(_ morning: Date, _ now: Moment) -> Date {
        let then = Moment(morning, calendar: now.calendar)
        guard let night = settings.nextNight, night.contains(then.minuteOfDay), startsNewDay(then) else { return morning }
        return then.next(minuteOfDay: night.end)
    }

    /// Seconds in the apps today, also in the one that is open now.
    func usedSeconds(at now: Date) -> TimeInterval {
        today.uses.values.map(\.seconds).reduce(0, +)
            + visits.values.map { $0.used(until: $0.lockedAt ?? now) }.reduce(0, +)
    }

    public func usedMinutes(at now: Date) -> Int { Int(usedSeconds(at: now) / 60) }

    // MARK: Rules

    public var passesLeft: Int { max(0, Rules.passesPerDay - today.normalPasses.count) }

    /// Seconds of free time left, also while it is being used.
    public func freeLeft(at now: Date) -> TimeInterval {
        let running = visits.values.filter { $0.passID == nil }.map { $0.used(until: now) }
        return max(0, Double(settings.freeMinutes * 60) - today.freeUsed - running.reduce(0, +))
    }

    public var hasEmergencyPass: Bool { !today.usedEmergency }
    /// False once a pass today ran over or the emergency pass was used.
    public var isTodayKept: Bool { today.wasKept }
    public var overstayedToday: Bool { today.overstayed }

    public func gate(at now: Moment) -> Gate {
        if let pass, pass.isRunning(at: now.date) { return .running(pass) }
        // During the setup the door is tried out, also at night.
        if !isSetUp { return .free(Double(Rules.standardFreeMinutes * 60)) }
        if settings.night.contains(now.minuteOfDay) { return .bedtime(until: opening(now.next(minuteOfDay: settings.night.end), now)) }
        let free = freeLeft(at: now.date)
        let limit = challengeLimit(at: now)
        if free >= Self.leastFree {
            if let limit, limit < Self.leastFree { return .held(until: challengeRests(now)) }
            return .free(min(free, limit ?? free))
        }
        guard passesLeft > 0 else { return .done(until: nextMorning(now)) }

        let bedtime = now.next(minuteOfDay: settings.night.start)
        if let last = today.normalPasses.map(\.end).max() {
            let wait = TimeInterval(Rules.waitBetweenPasses * 60)
            let next = last.addingTimeInterval(wait)
            // iPhone corrects its clock by a little now and then, and the wait still
            // holds. A much longer wait means the clock was changed. Ignore it.
            if next > now.date, next.timeIntervalSince(now.date) <= wait + Self.clockCorrection {
                return next < bedtime ? .waiting(until: next) : .done(until: nextMorning(now))
            }
        }
        let untilBedtime = Int(bedtime.timeIntervalSince(now.date) / 60)
        let most = min(Rules.longestPass, untilBedtime)
        guard most > 0 else { return .bedtime(until: opening(now.next(minuteOfDay: settings.night.end), now)) }
        let kept = limit.map { min(most, Int($0 / 60)) } ?? most
        if kept < 1 || challengeForbidsPass(at: now.date) { return .held(until: challengeRests(now)) }
        return .open(maxMinutes: kept)
    }

    /// When an app can be opened again without breaking the challenge.
    private func challengeRests(_ now: Moment) -> Date {
        guard let week = runningWeek, week.challenge == .mornings else { return nextMorning(now) }
        return now.last(minuteOfDay: settings.night.end).addingTimeInterval(TimeInterval(week.goal.evening * 60))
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
        case .running, .free:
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
        for key in visits.keys { endVisit(key, now: now.date) }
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
        usedPassID = pass.id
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

    // MARK: Check ins

    public var checkIns: [CheckInRecord] { today.checkIns }
    var passesOfToday: [Pass] { today.passes }
    /// When the first thing of this day happened.
    var dayStart: Date? { today.startedAt }
    /// An app came without its name, or a closing was never reported, so the
    /// counts can be wrong.
    var hasGaps: Bool {
        today.hasGaps == true || today.unreported?.isEmpty == false || today.uses[Self.nameless] != nil
    }

    func use(of app: GatedApp, now: Date) -> DayRecord.Use { today.uses[app.name] ?? DayRecord.Use() }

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
        app(for: shortcutText)?.name ?? Self.nameless
    }

    private static let nameless = "App with no name"

    // MARK: Automations

    public enum DoorProblem: Equatable, Sendable { case neverOpened, neverClosed, closingWrong, neverNoticed }

    /// What is wrong with the automations, as far as we can tell.
    public var doorProblem: DoorProblem? {
        isClosingWrong ? .closingWrong : !hasSeenOpening ? .neverOpened : !hasSeenClosing ? .neverClosed
            : hasSeenNotice != true ? .neverNoticed : nil
    }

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
            if endVisit(key, now: now.date) {
                note("\(key) opened again, but its last closing was not reported yet", now: now.date)
            }
        }
        // Only one app is on screen.
        for (other, visit) in visits where other != key {
            // Past the end, the closing report still has to say how late it was.
            if visit.end > now.date { endVisit(other, now: now.date) } else { visits[other]?.isOut = true }
        }
        switch gate(at: now) {
        case .running(let pass):
            usedPassID = pass.id
            start(key, passID: pass.id, end: pass.end, isDouble: isDouble, now: now)
            if !isDouble { note("\(key) opened, pass running, stayed out of the way (\(route))", now: now.date) }
            return false
        case .free(let left):
            let bedtime = now.next(minuteOfDay: settings.night.start)
            let end = min(now.date.addingTimeInterval(left), bedtime)
            start(key, passID: nil, end: end, isDouble: isDouble, now: now)
            if !isDouble { note("\(key) opened, \(Int(left / 60)) min of free time left (\(route))", now: now.date) }
            return false
        default:
            break
        }
        if isDouble { return true }
        waitingApp = app
        gateCount += 1
        frontRequestedAt = now.date
        note("\(key) opened, no pass, gate closed (\(route))", now: now.date)
        return true
    }

    private mutating func start(_ key: String, passID: UUID?, end: Date, isDouble: Bool, now: Moment) {
        visits[key] = Visit(passID: passID, end: end, openedAt: now.date)
        let left = Int(now.next(minuteOfDay: settings.night.start).timeIntervalSince(now.date) / 60)
        today.lastOpening = min(left, today.lastOpening ?? left)
        let awake = Int(now.date.timeIntervalSince(now.last(minuteOfDay: settings.night.end)) / 60)
        today.firstOpening = min(awake, today.firstOpening ?? awake)
        if !isDouble { today.uses[key, default: .init()].visits += 1 }
    }

    /// Takes the visit out and counts its time. False if there was none.
    @discardableResult
    private mutating func endVisit(_ key: String, isReported: Bool = false, now: Date) -> Bool {
        guard let visit = visits.removeValue(forKey: key) else { return false }
        today.uses[key, default: .init()].seconds += visit.used(until: visit.lockedAt ?? now)
        if !isReported {
            // The end passed and no closing came, so nobody knows when it was.
            if visit.end < now { today.hasGaps = true }
            today.unreported = (today.unreported ?? [:]).merging([key: now]) { $1 }
        }
        if visit.passID == nil { today.freeUsed += visit.used(until: now) }
        return true
    }

    /// What was opened to try the door during the setup does not count.
    mutating func forgetVisits() { visits = [:] }

    /// An empty day that began earlier, for the demo.
    mutating func startDemoDay(began: Date, now: Moment) {
        pass = nil
        usedPassID = nil
        visits = [:]
        waitingApp = nil
        recentMinutes = nil
        today = DayRecord(number: now.day(settings.night), startedAt: began)
    }

    /// Less free time was chosen while it runs.
    mutating func limitVisits(now: Date) {
        let left = freeLeft(at: now)
        for (key, visit) in visits where visit.passID == nil {
            visits[key]?.end = min(visit.end, now.addingTimeInterval(left))
        }
    }

    /// The alarm had to do the work. If no notification had started the automation,
    /// it is off or gone, and the door is not ready any more.
    public mutating func alarmAnswered(now: Date) {
        if let lastNotice, now.timeIntervalSince(lastNotice) < Self.noticeMemory { return }
        guard hasSeenNotice == true else { return }
        hasSeenNotice = false
        note("The automation for the end of the time did not run", now: now)
    }

    /// Runs with every notification of our app. Returns true if the time is up with
    /// a gated app still on screen, so our app must come to the front.
    public mutating func timeChecked(isPhoneLocked: Bool, now: Moment) -> Bool {
        advance(to: now)
        hasSeenNotice = true
        lastNotice = now.date
        let late = visits.filter { $0.value.isOut != true && $0.value.end <= now.date }.keys
        guard !late.isEmpty else { return false }
        for key in late {
            if isPhoneLocked {
                // Nobody is in the app. Look again later, without an alarm.
                let count = visits[key]?.lockedChecks ?? 0
                visits[key]?.lockedChecks = count + 1
                if visits[key]?.lockedAt == nil { visits[key]?.lockedAt = now.date }
                visits[key]?.nextCheck = now.date.addingTimeInterval(min(Self.firstCheck * pow(2, Double(count)), Self.longestCheck))
            } else if visits[key]?.lockedAt != nil {
                visits[key]?.lockedAt = nil
                visits[key]?.nextCheck = nil
                visits[key]?.unlockedAt = now.date
            }
        }
        note(isPhoneLocked ? "Time is up, but the phone is locked" : "Time is up and the app is still open", now: now.date)
        if !isPhoneLocked { timeUpCount = (timeUpCount ?? 0) + 1 }
        return !isPhoneLocked
    }

    /// A gated app was closed. Returns how long it was used past the end of its
    /// pass, or nil if it was never opened with a pass.
    @discardableResult
    public mutating func appClosed(_ shortcutText: String?, now: Moment) -> TimeInterval? {
        advance(to: now)
        let key = key(shortcutText)
        if let since = today.unreported?[key], (0..<Self.reportDelay).contains(now.date.timeIntervalSince(since)) {
            if visits[key] == nil {
                // Our app or another one was faster than this report.
                today.unreported?[key] = nil
            } else if hasSeenClosing, !isClosingWrong, now.date.timeIntervalSince(since) < Self.shortestVisit {
                today.unreported?[key] = nil
                // It could also be the new visit that was this short.
                today.hasGaps = true
                note("\(key) closed, reported after it was opened again", now: now.date)
                return nil
            }
        }
        guard let visit = visits[key] else {
            if let last = lastOpening, last.app == key, now.date.timeIntervalSince(last.date) >= Self.shortestVisit {
                // Our app was faster than this report, so the automation does work.
                hasSeenClosing = true
                // Closed at once and now again: the first report came from the opening.
                if last.closedAtOnce { isClosingWrong = true }
            }
            note("\(key) closed, no visit on record", now: now.date)
            return nil
        }
        let time = now.date.timeIntervalSince(visit.openedAt)
        if (0..<Self.shortestVisit).contains(time), visit.end > now.date, !hasSeenClosing || isClosingWrong
        {
            // Believing it would take back the alarm while the person is still inside.
            visits[key]?.hadQuickClosing = true
            if !hasSeenClosing { isClosingWrong = true }
            note("\(key) reported closed right after opening, ignored", now: now.date)
            return nil
        }
        hasSeenClosing = true
        isClosingWrong = visit.hadQuickClosing
        if (0..<Self.shortestVisit).contains(time) { lastOpening?.closedAtOnce = true }
        endVisit(key, isReported: true, now: now.date)
        return leave(visit, key: key, now: now.date)
    }

    private mutating func leave(_ visit: Visit, key: String, now: Date) -> TimeInterval {
        let left = visit.lockedAt ?? now
        let over = max(0, left.timeIntervalSince(max(visit.end, visit.unlockedAt ?? visit.end)))
        today.uses[key, default: .init()].seconds += over
        if visit.passID == nil {
            if over > Rules.grace { today.stayedPastFree = true }
        } else if var pass = today.passes.first(where: { $0.id == visit.passID }) {
            pass.over = max(pass.over, over)
            update(pass)
        } else if over > Rules.grace {
            // The pass belongs to a day that is already over.
            today.hadLateLeave = true
        }
        note(over > 0 ? "\(key) closed \(Self.seconds(over)) after the end" : "\(key) closed in time", now: now)
        return over
    }

    /// The visit to this app that is still going on, if there is one.
    public func openVisit(_ shortcutText: String?) -> Visit? {
        visits[key(shortcutText)]
    }

    /// What to tell the person about the end of a visit or a pass.
    public struct Signal: Equatable, Sendable {
        public let end: Date
        /// When to say that the time is almost up. Nil if it is too short for that.
        public var notice: Date?
        /// The phone was locked at the end, so nothing may ring.
        public var isQuiet = false

        /// Free time warns five minutes before its end, a pass or a short rest of it one.
        init(end: Date, start: Date, isPass: Bool) {
            self.end = end
            let length = end.timeIntervalSince(start)
            let lead: TimeInterval = !isPass && length > Rules.freeNotice ? Rules.freeNotice : Rules.passNotice
            // A notice right after the start helps nobody.
            if length >= lead + 30 { notice = end.addingTimeInterval(-lead) }
        }

        init(quietly end: Date) {
            self.end = end
            isQuiet = true
        }
    }

    /// The signal at the end of the visit that is going on, or of a pass that was
    /// just started and not used yet.
    public func signal(now: Date) -> Signal? {
        if let latest = visits.values.filter({ $0.isOut != true }).max(by: { $0.end < $1.end }) {
            if let check = latest.nextCheck { return Signal(quietly: check) }
            // The pass may have started a moment before its app was opened.
            return Signal(end: latest.end, start: latest.openedAt, isPass: latest.passID != nil)
        }
        guard let pass, usedPassID != pass.id, now >= pass.start,
            now < pass.end.addingTimeInterval(Self.signalTail) else { return nil }
        return Signal(end: pass.end, start: pass.start, isPass: true)
    }

    /// Our app is now on screen, so no gated app is.
    public mutating func cameToFront(now: Moment) {
        advance(to: now)
        // A late visit stays on record: its closing report arrives in a moment
        // and says how late it was.
        for key in visits.filter({ $0.value.end > now.date }).keys { endVisit(key, now: now.date) }
        for key in visits.keys { visits[key]?.isOut = true }
        if let pass, now.date >= pass.end { usedPassID = pass.id }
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
