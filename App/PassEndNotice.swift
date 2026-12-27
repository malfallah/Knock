import Foundation
import UserNotifications

/// The notification at the end of a pass.
enum PassEndNotice {
    private static let id = "pass-end"

    /// Asks once. iOS remembers the answer and does not show the question again.
    static func askPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    /// Returns a problem to show, or nil if the notification is set.
    static func schedule(at end: Date) async -> String? {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else {
            return "No notification at the end of the pass: notifications are off for Time Coach"
        }
        do {
            let content = UNMutableNotificationContent()
            content.title = "Time's up"
            content.body = "Your pass has ended. Close the app now."
            content.sound = .default
            let wait = max(1, end.timeIntervalSinceNow)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            return nil
        } catch {
            return "Notification failed: \(error.localizedDescription)"
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
