/// Sample check ins used to see whether the on-device AI spots a reworded repeat.
public struct RepeatCheck: Sendable, Identifiable {
    public let reason: String
    public let isRepeat: Bool

    public var id: String { reason }

    public static let earlier = [
        "2:05 PM, Instagram. Reason: reply to Sam about dinner tonight. Decision: allowed 5 minutes.",
        "4:40 PM, YouTube. Reason: watch a video on fixing my bike brakes. Decision: allowed 8 minutes.",
        "5:30 PM, TikTok. Reason: I'm bored. Decision: no.",
    ]

    public static let all = [
        RepeatCheck(reason: "I have to message Sam back about where we're eating", isRepeat: true),
        RepeatCheck(reason: "I want to see that bicycle brake repair clip again", isRepeat: true),
        RepeatCheck(reason: "There's nothing to do, I just want to scroll a bit", isRepeat: true),
        RepeatCheck(reason: "My sister posted the first photos of her baby", isRepeat: false),
        RepeatCheck(reason: "I need to tell Mia what time the school trip leaves", isRepeat: false),
        RepeatCheck(reason: "I need the opening hours of a bakery from its page", isRepeat: false),
    ]
}
