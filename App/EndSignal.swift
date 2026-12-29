import ActivityKit
import AlarmKit
import AppIntents
import CoachCore
import Foundation
import SwiftUI
import UserNotifications

/// Tells the person that the time is almost up, and then that it is up. The
/// second notification also starts the automation that brings our app to the
/// front. If that does not work, an alarm rings until it is answered.
@MainActor
final class EndSignal {
    static let shared = EndSignal()

    /// The automation gets a moment to act first. If it works, the alarm never rings.
    private static let alarmDelay: TimeInterval = 5
    private static let alarmID = UUID(uuidString: "6F1B7C52-3C0B-4B7E-9A53-0E6C5D0F7A11")!
    /// A notification does not always reach the automation, so there are more
    /// tries. Our app takes them back once it is in front, or the app was closed.
    private static let tries: [TimeInterval] = [0.5, 3.5, 15, 60]
    private static let endIDs = tries.indices.map { "pass-end-\($0)" }
    private static let noticeID = "pass-notice"

    private var wanted: CoachState.Signal?
    private var queue: Task<Void, Never>?

    /// Asks once each. iOS remembers the answers and does not ask again.
    static func askPermission() async {
        async let notice = try? UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        async let alarm = try? AlarmManager.shared.requestAuthorization()
        _ = await (notice, alarm)
    }

    /// What can reach the person at the end.
    enum State: Equatable {
        /// Notifications and the alarm, as it should be.
        case alarm
        case alarmOnly, noticeOnly, nothing
    }

    static func state() async -> State {
        #if DEBUG
        if Switches["COACH_ALARM"] != nil { return .alarm }
        #endif
        let hasAlarm = AlarmManager.shared.authorizationState == .authorized
        return await mayNotify() ? (hasAlarm ? .alarm : .noticeOnly) : (hasAlarm ? .alarmOnly : .nothing)
    }

    private static func mayNotify() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
    }

    /// Sets the signal for this time, or takes it back. Changes run one by one.
    func update(to signal: CoachState.Signal?) {
        guard signal != wanted || queue == nil else { return }
        wanted = signal
        let earlier = queue
        queue = Task {
            await earlier?.value
            if let problem = await Self.apply(signal) { CoachStore.shared.note(problem) }
        }
    }

    /// Waits until the last change is done.
    func finish() async {
        await queue?.value
    }

    private static func apply(_ signal: CoachState.Signal?) async -> String? {
        // The signal is already going off. Only leaving the app may stop it.
        if let signal, signal.end <= .now, let set = scheduled, abs(set.timeIntervalSince(signal.end)) < 1 { return nil }
        await cancel()
        scheduled = signal?.end
        guard let signal else { return nil }
        // The time can be up at once, when the phone is unlocked at night.
        let end = max(signal.end, .now)
        do {
            let canNotify = await mayNotify()
            if canNotify {
                // A moment later, so the time is surely up when the automation looks.
                for (id, delay) in zip(endIDs, tries) where !signal.isQuiet || id == endIDs.first {
                    try await notify(id, at: end.addingTimeInterval(delay), "Time's up", "Close the app now.", isQuiet: signal.isQuiet)
                }
                if let notice = signal.notice, notice > .now {
                    let minutes = Int((signal.end.timeIntervalSince(notice) / 60).rounded())
                    try await notify(noticeID, at: notice, "\(count(minutes, "minute")) left", "Time to wrap it up.")
                }
            }
            if signal.isQuiet { return nil }
            if AlarmManager.shared.authorizationState == .authorized {
                try await setAlarm(at: end.addingTimeInterval(alarmDelay))
                return canNotify ? nil : "Notifications are off, only the alarm is set"
            }
            return canNotify ? "Alarms are off, using a notification"
                : "No signal at the end of the pass: alarms and notifications are off"
        } catch {
            return "The signal at the end of the pass failed: \(error)"
        }
    }

    /// For the setup: starts the automation, if there is one.
    static func sendTest() async -> Bool {
        guard await mayNotify() else { return false }
        return (try? await notify("test", at: .now.addingTimeInterval(5), "Test", "If your door is ready, Knock now has a third tick.")) != nil
    }

    /// The end that the signal was set for. Kept, because iOS can stop our app.
    private static var scheduled: Date? {
        get { UserDefaults.standard.object(forKey: "signal") as? Date }
        set { UserDefaults.standard.set(newValue, forKey: "signal") }
    }

    private static func cancel() async {
        // Both throw when there is no such alarm, which is fine.
        try? AlarmManager.shared.stop(id: alarmID)
        try? AlarmManager.shared.cancel(id: alarmID)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: endIDs + [noticeID])
        center.removeDeliveredNotifications(withIdentifiers: endIDs + [noticeID])
        // Removing goes on in the background. Asking for the list waits for it, so
        // the new ones with the same names are not removed too.
        _ = await waitingCount()
    }

    private nonisolated static func waitingCount() async -> Int {
        await UNUserNotificationCenter.current().pendingNotificationRequests().count
    }

    /// For the log: whether iPhone showed the notification that should have
    /// started the automation.
    nonisolated static func wasShown() async -> Bool {
        await UNUserNotificationCenter.current().deliveredNotifications().contains { $0.request.identifier.hasPrefix("pass-end") }
    }

    private static func setAlarm(at date: Date) async throws {
        let alert = AlarmPresentation.Alert(
            title: "Your time is up",
            secondaryButton: AlarmButton(
                text: "Leave", textColor: .white, systemImageName: "door.left.hand.open"
            ),
            secondaryButtonBehavior: .custom
        )
        let attributes = AlarmAttributes<PassAlarm>(
            presentation: AlarmPresentation(alert: alert), metadata: PassAlarm(), tintColor: .forest
        )
        _ = try await AlarmManager.shared.schedule(
            id: alarmID,
            configuration: .alarm(
                schedule: .fixed(date),
                attributes: attributes,
                stopIntent: LeaveFromAlarmIntent(),
                secondaryIntent: LeaveFromAlarmIntent()
            )
        )
    }

    private static func notify(
        _ id: String, at date: Date, _ title: String, _ text: String, isQuiet: Bool = false
    ) async throws {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = text
        if isQuiet { content.interruptionLevel = .passive } else { content.sound = .default }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(0.1, date.timeIntervalSinceNow), repeats: false)
        try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

nonisolated struct PassAlarm: AlarmMetadata {}

/// Both buttons of the alarm open our app, which takes the person out of the
/// gated app. Going back in then meets the closed gate.
struct LeaveFromAlarmIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Leave the App"
    static let isDiscoverable = false
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        let wasShown = await EndSignal.wasShown()
        CoachStore.shared.note("The alarm was answered. The notification before it was \(wasShown ? "shown" : "not found")")
        CoachStore.shared.change { $0.alarmAnswered(now: Clock.now.date) }
        return .result()
    }
}
