import Foundation

/// An app behind the gate. The person picks these; nothing is built in for good.
public struct GatedApp: Codable, Hashable, Sendable, Identifiable {
    public let name: String
    let bundleID: String?
    let link: String?

    public var id: String { name.lowercased() }

    /// Opens the app. Nil when we do not know how; the person then opens it by hand.
    public var url: URL? { link.flatMap { URL(string: "\($0)://") } }

    init(_ name: String, bundleID: String? = nil, link: String? = nil) {
        self.name = name
        self.bundleID = bundleID
        self.link = link
    }

    /// The popular app that this text means, or a new app with this name.
    /// Nil when the text is empty.
    public init?(named text: String) {
        let text = Self.clean(text)
        guard !text.isEmpty else { return nil }
        self = Self.popular.first { $0.matches(text) } ?? GatedApp(text)
    }

    /// True for the app's name or its bundle ID. Sideloading adds a team ID to
    /// the end of the bundle ID, so that counts too.
    func matches(_ text: String) -> Bool {
        let text = Self.clean(text).lowercased()
        if text == id { return true }
        guard let bundleID = bundleID?.lowercased() else { return false }
        return text == bundleID || text.hasPrefix(bundleID + ".")
    }

    private static func clean(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
    }

    /// Suggestions with a known way to open them.
    public static let popular = [
        GatedApp("Instagram", bundleID: "com.burbn.instagram", link: "instagram"),
        GatedApp("TikTok", bundleID: "com.zhiliaoapp.musically", link: "snssdk1233"),
        GatedApp("YouTube", bundleID: "com.google.ios.youtube", link: "youtube"),
        GatedApp("Facebook", bundleID: "com.facebook.Facebook", link: "fb"),
        GatedApp("Snapchat", bundleID: "com.toyopagroup.picaboo", link: "snapchat"),
        GatedApp("X", bundleID: "com.atebits.Tweetie2", link: "twitter"),
        GatedApp("Threads", bundleID: "com.burbn.barcelona", link: "barcelona"),
        GatedApp("Reddit", bundleID: "com.reddit.Reddit", link: "reddit"),
        GatedApp("WhatsApp", bundleID: "net.whatsapp.WhatsApp", link: "whatsapp"),
        GatedApp("Messenger", bundleID: "com.facebook.Messenger", link: "fb-messenger"),
        GatedApp("Telegram", bundleID: "ph.telegra.Telegraph", link: "tg"),
        GatedApp("Discord", bundleID: "com.hammerandchisel.discord", link: "discord"),
        GatedApp("Pinterest", bundleID: "pinterest", link: "pinterest"),
        GatedApp("LinkedIn", bundleID: "com.linkedin.LinkedIn", link: "linkedin"),
        GatedApp("Netflix", bundleID: "com.netflix.Netflix", link: "nflx"),
        GatedApp("Twitch", bundleID: "tv.twitch", link: "twitch"),
        GatedApp("Spotify", bundleID: "com.spotify.client", link: "spotify"),
    ]
}
