import Foundation

/// "Hi" gets a hello. Only a message that is nothing but small talk counts, so
/// nothing here can open the door or shut it.
enum SmallTalk {
    enum Kind { case hello, howAreYou, whoAreYou, thanks, bye, time, what, why, sound, passes, howLong, help, upset, emergency, sad, myName, joke, question }

    static func kind(of text: String) -> Kind? {
        let words = text.lowercased().replacing("’", with: "'").split { !$0.isLetter && $0 != "'" }
            .map(String.init).filter { !fillers.contains($0) }
        let text = words.joined(separator: " ")
        // "I need to write to my mom" is a reason of its own.
        if text.contains(/\b(emergency|accident|ambulance|hospital|911|heart attack|dying)\b/), Reading(text).kind == nil { return .emergency }
        if text.contains(/\b(died|passed away|funeral|broke up|dumped me|(girlfriend|boyfriend|wife|husband) left( me)?|lost my (\w+ )?(mom|mum|dad|father|mother|brother|sister|friend|job|dog|cat|baby|grandma|grandpa|\w*father|\w*mother)|(i'?m|i am|i feel|feeling)( \w+)? (sad|depressed|lonely|heartbroken|down|alone)|(i'?m|i am|i feel|feeling) (sad|depressed|lonely|heartbroken|alone))\b/), Reading(text).kind == nil { return .sad }
        let hello = /(h[iu]+|he+y+|hello+|helo|hallo|hola|yo|hiya|howdy|sup|greetings|salam|salaam|assalamu? ?alaikum|marhaba|good (morning|afternoon|evening)|morning|evening)( (hi+|he+y+|hello+))?/
        let how = /(how are (you|u)|how r u|how're you|how is it going|how's it going|how do you do|what's up|whats up|wassup|how are you doing|how have you been|you ok|are you ok)( today)?/
        guard !text.isEmpty else { return nil }
        if text.wholeMatch(of: hello) != nil { return .hello }
        var rest = text[...]
        if let start = text.prefixMatch(of: hello), text[start.range.upperBound...].hasPrefix(" ") {
            rest = text[start.range.upperBound...].dropFirst()
        }
        // "Good. Who are you?"
        if let start = rest.prefixMatch(of: /(good|great|fine|ok|okay|nice|cool|i'm (good|fine|ok|great)|not bad) (?=\w)/), rest[start.range.upperBound...].wholeMatch(of: /(who|what) are you|and you|how are you|thanks|thank you/) != nil {
            rest = rest[start.range.upperBound...]
        }
        if rest.wholeMatch(of: /and you/) != nil || rest.wholeMatch(of: how) != nil { return .howAreYou }
        if rest.wholeMatch(of: /(who are you|who r u|how old are you|are you (chat ?gpt|gpt|siri|gemini|alexa|google|apple)|what are you|what's your name|what is your name|are you (an? )?(ai|bot|robot|real|human))/) != nil { return .whoAreYou }
        if rest.wholeMatch(of: /(thanks|thank you|thx|ty|thank u|many thanks|thanks a lot|thank you so much)/) != nil { return .thanks }
        // "Friend" is gone here, see the fillers. Alone it is no wish to look at them. "And I want to write to her" is one.
        let alone = text.trimmingCharacters(in: CharacterSet(charactersIn: " .,!?"))
        if alone.wholeMatch(of: /((because|but) )?my (\w+ )?(best|good|old|only|sister|brother|girlfriend|boyfriend|cousin|son|daughter) ((has|just|is) )?(moved|moving) away( \w+)?/) != nil
            || alone.wholeMatch(of: /((because|but) )?((i|i've|i have) )?(had|have|having|it was|it's been|today was) (such )?(a|an) ((really|very|so) )?(bad|terrible|awful|horrible|rough|hard) (day|week|time)( today)?/) != nil { return .sad }
        if rest.wholeMatch(of: /(what's|whats|what is|do you know|tell me|say) my name|who am i/) != nil { return .myName }
        if rest.wholeMatch(of: /(ok |okay |alright |thanks )?(bye|bye bye|goodbye|see you|see you later|good night)/) != nil { return .bye }
        if rest.wholeMatch(of: /(what time is it|what's the time|whats the time|what is the time|time)( now)?/) != nil { return .time }
        if rest.wholeMatch(of: /(what|huh|pardon|what do you mean|wdym|i don't understand|i don't get it|what does that mean|i didn't (understand|get it))/) != nil { return .what }
        if rest.wholeMatch(of: /(but )?(why|why not|how come|why no)/) != nil { return .why }
        if rest.wholeMatch(of: /((ok |okay )?(i'm |im |i am )?(so |really )?sorry|lol|haha+|hehe+|wow|cool|nice|really|seriously|ok|okay|oh|ah|great|are you serious)/) != nil { return .sound }
        if rest.wholeMatch(of: /(good|fine|i'm (good|fine|ok|okay|great)|not bad|all good)/) != nil { return .sound }
        if rest.contains(/^(how many|do i have( any)?|any) (more )?pass(es)?\b/) { return .passes }
        if rest.wholeMatch(of: /(for )?how (long|much time|many minutes)( (can|do|could) i (have|get|stay|open it))?( left| today| for)?/) != nil { return .howLong }
        if rest.wholeMatch(of: /(ok |okay )?(then |so )?(tell me )?(what (should|can|do) i do|what i (should|can) (do|say))( here| now| then)?|(ok |okay )?(so |and )?what (would|will|can) make you (say yes|open( it)?|change your mind)|(how does (this|it) work|how do i (get in|open it|get a pass)|what can i do( here)?|what should i (say|do|write|tell you)|what do you (want|need)( from me)?|help( me)?)/) != nil { return .help }
        if rest.wholeMatch(of: /(tell me|say|do you know) (a|another) joke( please)?|joke|make me laugh/) != nil { return .joke }
        if rest.wholeMatch(of: /(you|u) (sound|seem|look) (so |very |really |too )?(fake|annoying|weird|strange|like a (robot|bot))|(you are|you're|ur|u r|this is|knox is) (so |very |really |too )?(annoying|fake|stupid|dumb|mean|useless|boring|bad|rude|strict|crazy|the worst)|i hate (you|this|it)|shut up|stupid( app)?|idiot|leave me alone/) != nil { return .upset }
        return nil
    }

    private static let fillers: Set<String> = ["there", "man", "bro", "buddy", "mate", "dude", "friend", "dear", "again", "knox", "coach", "olive", "porter"]

    /// Friendly, by name, and never the same twice in a row.
    static func answer(to reason: String, in talk: Conversation, state: CoachState, or other: Kind? = nil) -> Answer? {
        guard let kind = kind(of: reason) ?? other else { return nil }
        let user = state.settings.userName, name = user.isEmpty ? "" : ", \(user)"
        let keeper = state.settings.keeperName, app = talk.app.name
        let replies = switch kind {
        case .hello: [
            "Hi\(name). What do you need from \(app)?",
            "Hello\(name). Good to see you. What's the plan?",
            "Hey\(name). What brings you to \(app)?",
        ]
        case .howAreYou: [
            "I'm well, thanks for asking. How is your day?",
            "All quiet at the door. What brings you to \(app)?",
        ]
        case .whoAreYou: ["I'm \(keeper), a small AI on your iPhone. I guard this door, so your time stays yours."]
        case .thanks: ["Any time\(name).", "You're welcome\(name)."]
        case .time: ["The clock at the top knows it best. What can I do for you?"]
        case .what: [
            "I mean that I need a reason first. What do you want to do in \(app)?",
            "Sorry, that was unclear. I only wonder what you would like to do in \(app).",
        ]
        case .why: [
            "Because your free time for today is used up. One clear thing to do still gets you in.",
            "I keep the door closed so the minutes stay yours. Is there one thing you need from \(app)?",
        ]
        case .sound: ["I'm here when you need me.", "Take your time."]
        case .passes: [state.passesLeft == 1 ? "One pass is left today. What would you use it for?" : "\(state.passesLeft) passes are left today. What do you need one for?"]
        case .howLong: ["Up to \(Rules.longestPass) minutes at a time, and only as long as your reason needs. What is it?"]
        case .help: ["Your free time is used up, so tell me one thing you want to do in \(app). If it makes sense, I open it for a few minutes."]
        case .emergency: [state.hasEmergencyPass
            ? "Then don't wait for me: the emergency pass is right below. Or tell me who you need to write to."
            : "Then call them, that is faster than any app. Or tell me who you need to write to."]
        case .sad: [
            "I'm sorry\(name). That is hard. Is there someone you want to write to?",
            "That sounds really hard. Take your time. I'm here, and so are the people who love you.",
        ]
        case .myName: [user.isEmpty ? "You never told me. There is a place for it in the settings." : "You're \(user), of course."]
        case .joke: [
            "Knock, knock. That is all I hear, all day long.",
            "When is a door not a door? When it's ajar.",
            "I wanted to tell you a joke about a broken key, but I can't get into it.",
        ]
        case .upset: ["I get that. I only guard the time you wanted to keep.", "Fair enough. I'm still on your side."]
        case .question: [
            "That one I can't answer. What do you need from \(app)?",
            "I only know this door, sorry. Is there something you need in there?",
            "No idea, honestly. I'm better with doors.",
        ]
        case .bye: ["See you\(name). Good choice.", "Take care\(name)."]
        }
        let said = Set(talk.turns.compactMap { if case .ask(let reply) = $0.outcome { reply } else { nil } })
        let start = state.checkIns.count + talk.turns.count
        let order = replies.indices.map { replies[(start + $0) % replies.count] }
        return Answer(decision: .talk, minutes: 0, reply: order.first { !said.contains($0) } ?? order[0])
    }
}
