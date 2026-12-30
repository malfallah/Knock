import Foundation

/// "Hi" gets a hello. Only a message that is nothing but small talk counts, so
/// nothing here can open the door or shut it.
enum SmallTalk {
    enum Kind { case hello, howAreYou, whoAreYou, thanks, bye, time, what, why, sound }

    static func kind(of text: String) -> Kind? {
        let words = text.lowercased().replacing("’", with: "'").split { !$0.isLetter && $0 != "'" }
            .map(String.init).filter { !fillers.contains($0) }
        let text = words.joined(separator: " ")
        let hello = /(h[iu]+|he+y+|hello+|helo|hallo|hola|yo|hiya|howdy|sup|greetings|salam|salaam|assalamu? ?alaikum|marhaba|good (morning|afternoon|evening)|morning|evening)( (hi+|he+y+|hello+))?/
        let how = /(how are (you|u)|how r u|how're you|how is it going|how's it going|how do you do|what's up|whats up|wassup|how are you doing|how have you been|you ok|are you ok)( today)?/
        guard !text.isEmpty else { return nil }
        if text.wholeMatch(of: hello) != nil { return .hello }
        var rest = text[...]
        if let start = text.prefixMatch(of: hello), text[start.range.upperBound...].hasPrefix(" ") {
            rest = text[start.range.upperBound...].dropFirst()
        }
        if rest.wholeMatch(of: how) != nil { return .howAreYou }
        if rest.wholeMatch(of: /(who are you|who r u|what are you|what's your name|what is your name|are you (an? )?(ai|bot|robot|real|human))/) != nil { return .whoAreYou }
        if rest.wholeMatch(of: /(thanks|thank you|thx|ty|thank u|many thanks|thanks a lot|thank you so much)/) != nil { return .thanks }
        if rest.wholeMatch(of: /(bye|bye bye|goodbye|see you|see you later|good night)/) != nil { return .bye }
        if rest.wholeMatch(of: /(what time is it|what's the time|whats the time|what is the time|time)( now)?/) != nil { return .time }
        if rest.wholeMatch(of: /(what|huh|sorry|pardon|what do you mean|wdym|i don't understand|i don't get it|what does that mean|i didn't (understand|get it))/) != nil { return .what }
        if rest.wholeMatch(of: /(but )?(why|why not|how come|why no)/) != nil { return .why }
        if rest.wholeMatch(of: /(lol|haha+|hehe+|wow|cool|nice|really|seriously|ok|okay|oh|ah|great|are you serious)/) != nil { return .sound }
        return nil
    }

    private static let fillers: Set<String> = ["there", "man", "bro", "buddy", "mate", "dude", "friend", "dear", "again", "knox", "coach", "olive", "porter"]

    /// Friendly, by name, and never the same twice in a row.
    static func answer(to reason: String, in talk: Conversation, state: CoachState) -> Answer? {
        guard let kind = kind(of: reason) else { return nil }
        let user = state.settings.userName, name = user.isEmpty ? "" : ", \(user)"
        let keeper = state.settings.keeperName, app = talk.app.name
        let replies = switch kind {
        case .hello: [
            "Hi\(name). What do you need from \(app)?",
            "Hello\(name). Good to see you. What's the plan?",
            "Hey\(name). What brings you to \(app)?",
        ]
        case .howAreYou: [
            "I'm well, thanks for asking. What can I do for you?",
            "All quiet at the door. What brings you to \(app)?",
        ]
        case .whoAreYou: ["I'm \(keeper). I guard this door, so your time stays yours."]
        case .thanks: ["Any time\(name).", "You're welcome\(name)."]
        case .time: ["The clock at the top knows it best. What can I do for you?"]
        case .what: [
            "I mean that I need a reason first. What do you want to do in \(app)?",
            "Let me say it simply: tell me the one thing you want to do in \(app).",
        ]
        case .why: [
            "Because your free time for today is used up. One clear thing to do still gets you in.",
            "I keep the door closed so the minutes stay yours. Is there one thing you need from \(app)?",
        ]
        case .sound: ["I'm here when you need me.", "Take your time."]
        case .bye: ["See you\(name). Good choice.", "Take care\(name)."]
        }
        let said = Set(talk.turns.compactMap { if case .ask(let reply) = $0.outcome { reply } else { nil } })
        let start = state.checkIns.count + talk.turns.count
        let order = replies.indices.map { replies[(start + $0) % replies.count] }
        return Answer(decision: .talk, minutes: 0, reply: order.first { !said.contains($0) } ?? order[0])
    }
}
