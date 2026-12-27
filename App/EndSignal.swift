import ActivityKit
import AlarmKit
import AppIntents
import Foundation
import SwiftUI
import UserNotifications

/// Tells the person that the pass is over while they are still in the app: an
/// alarm that rings until it is answered, or a notification if alarms are off.
@MainActor
final class EndSignal {
    static let shared = EndSignal()

    /// The guard gets a moment to act first. If it works, the alarm never rings.
    private static let alarmDelay: TimeInterval = 5
    private static let alarmID = UUID(uuidString: "6F1B7C52-3C0B-4B7E-9A53-0E6C5D0F7A11")!
    private static let noticeID = "pass-end"

    private var wanted: Date?
    private var queue: Task<Void, Never>?

    /// Asks once each. iOS remembers the answers and does not ask again.
    static func askPermission() async {
        async let notice = try? UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        async let alarm = try? AlarmManager.shared.requestAuthorization()
        _ = await (notice, alarm)
    }

    /// What can reach the person at the end.
    enum State: Equatable { case alarm, noticeOnly, nothing }

    static func state() async -> State {
        #if DEBUG
        if Switches["COACH_ALARM"] != nil { return .alarm }
        #endif
        if AlarmManager.shared.authorizationState == .authorized { return .alarm }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized ? .noticeOnly : .nothing
    }

    /// Sets the signal for this time, or takes it back. Changes run one by one.
    func update(to end: Date?) {
        guard end != wanted || queue == nil else { return }
        wanted = end
        let earlier = queue
        queue = Task {
            await earlier?.value
            if let problem = await Self.apply(end) { CoachStore.shared.note(problem) }
        }
    }

    /// Waits until the last change is done.
    func finish() async {
        await queue?.value
    }

    private static func apply(_ end: Date?) async -> String? {
        // The signal is already going off. Only leaving the app may stop it.
        if let end, end <= .now, let set = scheduled, abs(set.timeIntervalSince(end)) < 1 { return nil }
        cancel()
        scheduled = end
        guard var end else { return nil }
        // The time can be up at once, when the phone is unlocked at night.
        end = max(end, .now)
        do {
            if AlarmManager.shared.authorizationState == .authorized {
                try await setAlarm(at: end.addingTimeInterval(alarmDelay))
                return nil
            }
            guard await UNUserNotificationCenter.current().notificationSettings()
                .authorizationStatus == .authorized
            else { return "No signal at the end of the pass: alarms and notifications are off" }
            try await setNotice(at: end)
            return "Alarms are off, using a notification"
        } catch {
            return "The signal at the end of the pass failed: \(error)"
        }
    }

    /// The end that the signal was set for. Kept, because iOS can stop our app.
    private static var scheduled: Date? {
        get { UserDefaults.standard.object(forKey: "signal") as? Date }
        set { UserDefaults.standard.set(newValue, forKey: "signal") }
    }

    private static func cancel() {
        // Both throw when there is no such alarm, which is fine.
        try? AlarmManager.shared.stop(id: alarmID)
        try? AlarmManager.shared.cancel(id: alarmID)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [noticeID])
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

    private static func setNotice(at end: Date) async throws {
        let content = UNMutableNotificationContent()
        content.title = "Time's up"
        content.body = "Close the app now."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, end.timeIntervalSinceNow), repeats: false
        )
        try await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: noticeID, content: content, trigger: trigger)
        )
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
        CoachStore.shared.note("The alarm was answered")
        return .result()
    }
}
