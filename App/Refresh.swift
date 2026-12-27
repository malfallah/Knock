import Foundation
import UserNotifications

/// A free Apple ID signs apps for 7 days. This reminds the person a day before.
enum Refresh {
    /// When the app stops opening. Nil on a simulator.
    static let expiry: Date? = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
            let data = try? Data(contentsOf: url),
            let start = data.range(of: Data("<?xml".utf8)),
            let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
            let plist = try? PropertyListSerialization.propertyList(
                from: data[start.lowerBound..<end.upperBound], format: nil
            ) as? [String: Any]
        else { return nil }
        return plist["ExpirationDate"] as? Date
    }()

    static func remind() async {
        let id = "refresh"
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard let expiry else { return }
        let left = expiry.addingTimeInterval(-86_400).timeIntervalSinceNow
        guard left > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Refresh \(Variant.name)"
        content.body = "It stops opening tomorrow. Refresh it in the app you installed it with. Your tree stays."
        content.sound = .default
        try? await center.add(UNNotificationRequest(
            identifier: id, content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: left, repeats: false)
        ))
    }
}
