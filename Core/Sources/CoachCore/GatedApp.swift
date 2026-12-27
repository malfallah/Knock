import Foundation

/// The apps behind the gate.
public enum GatedApp: String, CaseIterable, Codable, Sendable, Identifiable {
    case instagram = "Instagram"
    case tiktok = "TikTok"
    case youtube = "YouTube"

    public var id: String { rawValue }

    /// The link that opens the app.
    public var url: URL {
        switch self {
        case .instagram: URL(string: "instagram://")!
        case .tiktok: URL(string: "snssdk1233://")!
        case .youtube: URL(string: "youtube://")!
        }
    }

    var bundleID: String {
        switch self {
        case .instagram: "com.burbn.instagram"
        case .tiktok: "com.zhiliaoapp.musically"
        case .youtube: "com.google.ios.youtube"
        }
    }

    /// Finds the app from what a Shortcuts automation sent: a typed name, or
    /// whatever text Shortcuts makes from its own input (a name or a bundle ID).
    public init?(shortcutText: String?) {
        guard let text = shortcutText?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              let match = Self.allCases.first(where: {
                  text == $0.rawValue.lowercased() || text == $0.bundleID
              })
        else { return nil }
        self = match
    }
}
