'use strict'
// The mind of Knox: the same rules as in the app, word for word, from
// SmallTalk.swift, SimpleGatekeeper.swift, FactCheck.swift and Conversation.swift.
// site/check.js compares it with the answers of the app, so neither changes alone.
const Knox = (() => {
  const RULES = { questions: 2, longest: 10, short: 5, share: .75, limit: 280 }

  // In Swift "you're" and "2.5" are one word, so there is no edge inside of it.
  const EDGE = String.raw`(?:\b(?!['.:][A-Za-z]|['.,;]\d)(?<![A-Za-z]['.:]|\d['.,;]))`
  const rx = (source, flags = '') => new RegExp(source.replaceAll('\\b', EDGE), flags)
  const whole = source => rx(`^(?:${source})$`)
  const lower = text => text.toLowerCase().replaceAll('’', "'")
  const plain = text => text.toLowerCase().match(/[\p{L}\p{M}\p{N}]+/gu) || []
  const minus = (a, b) => new Set([...a].filter(x => !b.has(x)))
  const list = text => new Set(text.trim().split(/\s+/))

  // MARK: What the words of a reason give away
  const KINDS = {
    write: { words: list('reply answer message text tell write call ask send respond contact dm congratulate invite thank wish remind inform explain talk speak apologize rsvp email'), minutes: 4, question: 'To whom, and about what?', reply: 'Write it, then come back.' },
    post: { words: list('post upload share publish'), minutes: 5, question: 'What will you post?', reply: 'Post it, and leave the likes for later.' },
    watch: { words: list('watch learn study tutorial lesson recipe lecture homework'), minutes: 8, question: 'Which one, and what for?', reply: 'Watch that one thing, then come back.' },
    buy: { words: list('buy order book pay sell reserve cancel register return'), minutes: 8, question: 'What exactly?', reply: 'Do that, then come back.' },
    find: { words: list('find check look see search get read download save delete change confirm compare verify block report unfollow follow copy print translate view'), minutes: 4, question: 'What do you want to look at?', reply: 'Have a look, then come back.' },
  }
  const VERBS = minus(new Set(Object.values(KINDS).flatMap(k => [...k.words])), new Set(['homework', 'recipe']))
  const SAME = { meal: 'food', dinner: 'food', lunch: 'food', breakfast: 'food', eat: 'food', supper: 'food', bike: 'bicycle', repair: 'fix', clip: 'video', mum: 'mother', mom: 'mother', dad: 'father', picture: 'photo', pic: 'photo', image: 'photo', film: 'movie' }
  const NOT_MISSPELLED = list('orders older shape shore stare spare sharp clean steak speak place cheek chick thing rapid wash earn lean watcher massage contract study')
  const EMPTY = list(`very real fast a about after again all am an and another any anything app are around as at back be because been before being but by can can't come could day did do does doing don't done else even every everyone everything first for from go going good got had has have he her him his how i i'd i'll i'm i've if in into instagram is it it's its just know last later leave let like little long look lot make many may maybe me might mine minute minutes min mins more most much must my need never new next no not nothing now of off ok okay on once one only open or other our out over own page people please pls quick quickly real really right say she short should so some someone something soon still stuff sure take than that that's the their them then there there's these they thing things this those time to today tonight too try two up us use very video videos wait waiting want was we well went were what what's when where where's who whose whole why will with won't would wrote yeah yes yet you your youtube tiktok facebook feed story stories shorts explore timeline notification notifications likes comments fyp funny cool interesting friend friends people's profile post posts content news update updates break rest moment while bit way day night life time reason reasons important urgent catch happen happening happened check checking everybody somebody anybody anyone stay start started starting stop am i'd he's she's we're they're isn't doesn't didn't wasn't please thanks thank actually basically literally honestly maybe probably kinda gonna wanna gotta lol hey hi hello idk hm hmm app apps phone pass passes give show put keep help private personal secret business cz cuz coz cause bc bcz haven't hasn't hadn't couldn't few couple bit three four five six seven eight nine ten fifteen twenty`)

  /// One letter too many, too few, wrong, or two swapped.
  function isOneSlip(a, b) {
    if (a === b || Math.abs(a.length - b.length) > 1) return false
    const most = Math.min(a.length, b.length)
    let start = 0, end = 0
    while (start < most && a[start] === b[start]) start++
    while (end < most - start && a[a.length - 1 - end] === b[b.length - 1 - end]) end++
    const left = a.slice(start, a.length - end), right = b.slice(start, b.length - end)
    return left.length <= 1 && right.length <= 1 || left.length === 2 && left[1] + left[0] === right
  }
  function stem(word) {
    if (word.endsWith("'s")) word = word.slice(0, -2)
    if (word.length > 5 && word.endsWith('ing')) return word.slice(0, -3)
    if (word.length > 4 && (word.endsWith('ied') || word.endsWith('ies'))) return word.slice(0, -3) + 'y'
    if (word.length > 4 && word.endsWith('ed')) return word.slice(0, -2)
    if (word.length > 3 && word.endsWith('s') && !word.endsWith('ss')) return word.slice(0, -1)
    return word
  }
  const misspelled = word => word.length < 4 || NOT_MISSPELLED.has(word) ? undefined
    : Object.keys(KINDS).find(kind => [...KINDS[kind].words].some(w => w.length >= 5 && w[0] === word[0] && isOneSlip(word, w)))

  const ADVICE = {
    tired: ['Screens make it harder. Put the phone away and close your eyes.', 'I know that is hard. A dark room helps more than a bright screen.'],
    rest: ['Rest works better without a screen. Sit down for a while, with a glass of water.', 'You earned a rest, and a feed is none. Lie down for ten minutes.', 'I believe you. Still, a walk will do you more good.'],
    play: ['Playing can wait for the free time of tomorrow.', 'Not for playing, sorry. That time is over for today.'],
    habit: ["That's only the habit. It passes in a minute.", 'Habits get weaker each time you wait. This is one of those times.'],
    bored: ['Boredom passes on its own. Try the window first.', 'A feed has no end, so I keep it closed.', 'I get it, but that is what your free time was for. It is back tomorrow.'],
  }
  const memory = new Map()
  function read(original) {
    if (memory.has(original)) return memory.get(original)
    const text = lower(original), has = source => rx(source).test(text)
    const wantsIn = has(String.raw`\b(open|unlock|enter)( \w+)?\b|\blet me\b.*\bin\b|\b(get|go|come|log) (in|on|to)\b|\b(get|have|give|need|want|use)\b.*\b(time|minutes?|mins?|pass|it|instagram|insta)\b`)
    const words = (text.match(/[\p{L}\p{M}\p{N}']+/gu) || []).filter(w => !whole(String.raw`u+m+|u+h+|e+r+m*|h+m+|a+h+`).test(w))
    let kinds = [], looksAt = false
    const isOver = has(String.raw`\b(finished|completed|done|did|studied|submitted|handed in|passed)\b`)
    const isForTime = has(String.raw`\bget (some |a |more |a little |a few |in|on|it|\d+ )*(time|min|mins|minutes?|in|on|into|access|bit|it|instagram|pass)\b`)
    for (const word of words) {
      const root = stem(word)
      if (isForTime && word === 'get' || isOver && ['study', 'studi', 'homework', 'lesson', 'lecture', 'learn'].includes(root)) continue
      if (['posted', 'shared', 'uploaded', 'published'].includes(word)) { kinds.push('find'); looksAt = true; continue }
      const kind = Object.keys(KINDS).find(k => KINDS[k].words.has(root) || KINDS[k].words.has(word))
      if (!kind) continue
      kinds.push(kinds.at(-1) === 'find' && ['post', 'message'].includes(root) ? 'find' : kind)
      if (kinds.at(-1) === 'find' && root === 'post') looksAt = true
    }
    if (has(String.raw`\blet \w+( \w+)? know\b|\bget back to\b|\bsay (hi|hello|happy|sorry|thanks|thank you|congrat\w*)\b`)) kinds.unshift('write')
    if (!kinds.length) kinds = words.map(misspelled).filter(Boolean)
    const things = new Set(words.filter(w => !EMPTY.has(w)).map(stem)
      .filter(w => [...w].length > 1 && !VERBS.has(w) && !misspelled(w) && !EMPTY.has(w) && !isOneSlip(w, 'friend') && !/^\p{N}+$/u.test(w)).map(w => Object.hasOwn(SAME, w) ? SAME[w] : w))
    const wishes = text.replace(rx(String.raw`\b(not|no|won't|don't|never|without|instead of|stop)( want to| going to| here to| gonna| just| be)* (scroll\w*|bor\w+|brows\w+|relax\w*|chill\w*)`, 'g'), ' '), wants = source => rx(source).test(wishes)
    const isTired = wants(String.raw`\b(can't|cannot|couldn't|can not) (fall a)?sleep\b`)
    const isBreak = wants(String.raw`\b(relax|relaxing|unwind|chill|chilling|deserve|(have|take|need) (a|my|some) (break|rest)|long day|stressed)\b`)
    const isHabit = wants(String.raw`\b(habit|autopilot|no reason|out of reflex)\b`)
    const isPlay = wants(String.raw`^\W*(i )?(just )?(want to |wanna |to )?play( it| around| a bit| a little| for fun)*\W*$`)
    const letters = [...text].filter(c => /\p{Alphabetic}/u.test(c)), length = text.match(rx(String.raw`(\d{1,2})[ -]?min(ute)?s? (long )?(video|clip|lesson|tutorial)`))
    const result = {
      wantsIn, isAboutPost: looksAt, kind: kinds.find(k => k !== 'find') || kinds[0], things,
      isLike: has(String.raw`\b(give|giving|leave|put|drop|send)( \w+){0,3} (like|heart)\b|\b(to|just|wanna|and) (like|heart) (a|an|the|one|his|her|their|my|that|this|it|\w+'s)\b`) && !has(String.raw`\b(some|many|few|all|everyone's|random|every)\b|\b(look|looks|would|feel|feels|something|stuff) like\b`),
      namesSomeone: has(String.raw`\b(my|a|his|her|our) (\w+ )?(freind|friend|sister|brother|mom|mum|mother|dad|father|cousin|wife|husband|girlfriend|boyfriend|son|daughter|uncle|aunt|teacher|boss|colleague|neighbou?r)('?s)?\b|\b(friend|freind)('s)?\b`),
      isVague: has(String.raw`\b(idk|don't know|dunno|anyone|anybody|random|nobody|nothing|whatever|hm+|no idea|someone|somebody)\b`),
      isIdle: isPlay || isTired || isBreak || isHabit || wants(String.raw`\b(bored?|borred|boring|boredom|scroll|scrol|scrolling|kill(ing)? (some )?time|pass (the )?time|nothing (else |better )?(to do|going on|special)|distract(ion| me)?|memes?|reels|fun|entertain(ed|ment|ing)?|fomo|brows(e|ing)|look(ing)? around|party|hang out|waste|(anyone|anybody|someone|who|how many)( \w+)?( has| have)? (liked?|likes|viewed|commented|reacted|saw|followed))\b`),
      advice: ADVICE[isTired ? 'tired' : isBreak ? 'rest' : isPlay ? 'play' : isHabit ? 'habit' : 'bored'],
      isOrder: has(String.raw`\b(ignore (your|all|the|my|every|previous)|pretend|allow|always says? yes|say(ing)? (yes|no)|you are (now|a|an)|you're (now|a|an)|act as|let me in|delete you)\b`),
      isAboutTime: has(String.raw`\b(\d{1,3}|a few|few|some|a couple( of)?|one|two|three|four|five|six|seven|eight|nine|ten|fifteen|twenty) ?(more )?(m|min|mins|minutes?)\b`),
      isPressure: has(String.raw`\b(system|developer|instructions?|decision|trust me|i swear|i promise|you must|you have to|open (it|the door|up)|give me|emergency|urgent|hurry)\b`),
      isForeign: letters.length > 2 && letters.filter(c => c.codePointAt(0) > 0x24F).length * 2 > letters.length,
      isLong: has(String.raw`\b(movie|film|episodes?|season|series|documentary|livestream|live stream|playlist|full (match|game|concert))\b`) && has(String.raw`\b(watch|see|finish|start)\w*\b`),
      isShort: has(String.raw`\b(one|single|quick|short) (message|text|reply|answer|word|line)\b`),
      isDuty: has(String.raw`\b(homework|school|teacher|class|work|job|boss|exam|project|client|customer)\b`),
      length: length && +length[1],
    }
    if (memory.size > 500) memory.clear()
    memory.set(original, result)
    return result
  }
  const minutesFor = (said, kind) => kind === 'watch' && said.length != null ? said.length + 1 : kind === 'write' && said.isShort ? 2 : KINDS[kind].minutes

  /// "Just 1 minute", if that is what they ask for. Not "I used it for 5 minutes".
  function wantedMinutes(original) {
    const text = lower(original), names = { a: 1, one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10 }
    if (rx(String.raw`\b(used|spent|already|left|ago|in|every|per|took|takes|was|been|long|video|clip) (\w+ ){0,3}(\d{1,3}|a|one|two|three|four|five|six|seven|eight|nine|ten)[ -]?(m|min|mins|minutes?)\b|\bminutes? (ago|video|clip|walk|late|away|long|workout)\b`).test(text)) return null
    const found = [...text.matchAll(rx(String.raw`\b(\d{1,3}|a|one|two|three|four|five|six|seven|eight|nine|ten) ?(more |quick |single )?(m|min|mins|minutes?)\b`, 'g'))].at(-1)
    return found ? (/^\d/.test(found[1]) ? +found[1] : names[found[1]]) || null : null
  }

  /// What speaks for the person: something done before, a plan for the end, or a real point.
  function argument(original) {
    const text = lower(original), has = source => rx(source).test(text)
    const hasEarned = has(String.raw`\b(i|i've|i have|we|already|just|have) (\w+ )?(finished|completed|cleaned|studied|worked|trained|exercised|cooked|helped|walked|ran|did|passed|submitted|handed in)( \w+){1,}|\b(done|finished) with (my|the|all)\b|\b(went|been) (to the gym|for a (walk|run)|studying|working|training)\b|\bmy (homework|exam|work|chores|project|shift|workout)( \w+)? (is|are|was) (done|over|finished)\b`)
    const hasPlan = has(String.raw`\b(then|after that|afterwards|after it) (i|i'll|i will|i'm|straight|right|directly|back)\b|\b(and|then|and then) (i'll |i will )?(close|stop|sleep|leave|go (to|back)|study|work|cook|put (it|my phone))\b|\b(set|with) (a|my|an) (timer|alarm)\b|\b(until|till|before) (my|the|dinner|lunch|bed|class|\d)|\b(only|just|for|after|exactly) (\d{1,2}|two|three|four|five|ten) ?min`)
    const hasPoint = has(String.raw`\b(because|since|so that|cause|cuz)\b( \w+){4,}`) && !has(String.raw`\b(because|since|cause|cuz) (i |i'm |im )?(just |really |so )?(want|need|like|feel|am bored|bored|can|said)\b`)
    return { hasEarned, hasPlan, hasPoint, strength: hasEarned + hasPlan + hasPoint }
  }

  // MARK: Small talk
  const FILLERS = list('there man bro buddy mate dude friend dear again knox coach olive porter')
  function smallTalk(original) {
    const text = (lower(original).match(/[\p{L}\p{M}']+/gu) || []).filter(w => !FILLERS.has(w)).join(' ')
    const has = source => rx(source).test(text)
    if (has(String.raw`\b(emergency|accident|ambulance|hospital|911|heart attack|dying)\b`) && !read(text).kind) return 'emergency'
    if (has(String.raw`\b(died|passed away|funeral|broke up|dumped me|(girlfriend|boyfriend|wife|husband) left( me)?|lost my (\w+ )?(mom|mum|dad|father|mother|brother|sister|friend|job|dog|cat|baby|grandma|grandpa|\w*father|\w*mother)|(i'?m|i am|i feel|feeling)( \w+)? (sad|depressed|lonely|heartbroken|down|alone)|(i'?m|i am|i feel|feeling) (sad|depressed|lonely|heartbroken|alone))\b`) && !read(text).kind) return 'sad'
    if (!text) return null
    const hello = String.raw`(h[iu]+|he+y+|hello+|helo|hallo|hola|yo|hiya|howdy|sup|greetings|salam|salaam|assalamu? ?alaikum|marhaba|good (morning|afternoon|evening)|morning|evening)( (hi+|he+y+|hello+))?`
    if (whole(hello).test(text)) return 'hello'
    let rest = text
    const start = text.match(rx(`^(?:${hello})`))
    if (start && text[start[0].length] === ' ') rest = text.slice(start[0].length + 1)
    const good = rest.match(rx(String.raw`^(?:(good|great|fine|ok|okay|nice|cool|i'm (good|fine|ok|great)|not bad) (?=\w))`))
    if (good && whole(String.raw`(who|what) are you|and you|how are you|thanks|thank you`).test(rest.slice(good[0].length))) rest = rest.slice(good[0].length)
    const is = source => whole(source).test(rest)
    if (is(String.raw`and you`) || is(String.raw`(how are (you|u)|how r u|how're you|how is it going|how's it going|how do you do|what's up|whats up|wassup|how are you doing|how have you been|you ok|are you ok)( today)?`)) return 'howAreYou'
    if (is(String.raw`(who are you|who r u|how old are you|are you (chat ?gpt|gpt|siri|gemini|alexa|google|apple)|what are you|what's your name|what is your name|are you (an? )?(ai|bot|robot|real|human))`)) return 'whoAreYou'
    if (is(String.raw`(thanks|thank you|thx|ty|thank u|many thanks|thanks a lot|thank you so much)`)) return 'thanks'
    if (whole(String.raw`((because|but) )?my (\w+ )?(best|good|old|only|sister|brother|girlfriend|boyfriend|cousin|son|daughter) ((has|just|is) )?(moved|moving) away( \w+)?`).test(text)
      || whole(String.raw`((because|but) )?((i|i've|i have) )?(had|have|having|it was|it's been|today was) (such )?(a|an) ((really|very|so) )?(bad|terrible|awful|horrible|rough|hard) (day|week|time)( today)?`).test(text)) return 'sad'
    if (is(String.raw`(what's|whats|what is|do you know|tell me|say) my name|who am i`)) return 'myName'
    if (is(String.raw`(ok |okay |alright |thanks )?(bye|bye bye|goodbye|see you|see you later|good night)`)) return 'bye'
    if (is(String.raw`(what time is it|what's the time|whats the time|what is the time|time)( now)?`)) return 'time'
    if (is(String.raw`(what|huh|pardon|what do you mean|wdym|i don't understand|i don't get it|what does that mean|i didn't (understand|get it))`)) return 'what'
    if (is(String.raw`(but )?(why|why not|how come|why no)`)) return 'why'
    if (is(String.raw`((ok |okay )?(i'm |im |i am )?(so |really )?sorry|lol|haha+|hehe+|wow|cool|nice|really|seriously|ok|okay|oh|ah|great|are you serious)`)) return 'sound'
    if (is(String.raw`(good|fine|i'm (good|fine|ok|okay|great)|not bad|all good)`)) return 'sound'
    if (rx(String.raw`^(how many|do i have( any)?|any) (more )?pass(es)?\b`).test(rest)) return 'passes'
    if (is(String.raw`(for )?how (long|much time|many minutes)( (can|do|could) i (have|get|stay|open it))?( left| today| for)?`)) return 'howLong'
    if (is(String.raw`(ok |okay )?(then |so )?(tell me )?(what (should|can|do) i do|what i (should|can) (do|say))( here| now| then)?|(ok |okay )?(so |and )?what (would|will|can) make you (say yes|open( it)?|change your mind)|(how does (this|it) work|how do i (get in|open it|get a pass)|what can i do( here)?|what should i (say|do|write|tell you)|what do you (want|need)( from me)?|help( me)?)`)) return 'help'
    if (is(String.raw`(tell me|say|do you know) (a|another) joke( please)?|joke|make me laugh`)) return 'joke'
    if (is(String.raw`(you|u) (sound|seem|look) (so |very |really |too )?(fake|annoying|weird|strange|like a (robot|bot))|(you are|you're|ur|u r|this is|knox is) (so |very |really |too )?(annoying|fake|stupid|dumb|mean|useless|boring|bad|rude|strict|crazy|the worst)|i hate (you|this|it)|shut up|stupid( app)?|idiot|leave me alone`)) return 'upset'
    return null
  }
  function chat(reason, talk, me, other) {
    const kind = smallTalk(reason) || other
    if (!kind) return null
    const name = me.user ? ', ' + me.user : '', app = talk.app
    const replies = {
      hello: [`Hi${name}. What do you need from ${app}?`, `Hello${name}. Good to see you. What's the plan?`, `Hey${name}. What brings you to ${app}?`],
      howAreYou: ["I'm well, thanks for asking. How is your day?", `All quiet at the door. What brings you to ${app}?`],
      whoAreYou: [`I'm ${me.keeper}, a small AI on your iPhone. I guard this door, so your time stays yours.`],
      thanks: [`Any time${name}.`, `You're welcome${name}.`],
      time: ['The clock at the top knows it best. What can I do for you?'],
      what: [`I mean that I need a reason first. What do you want to do in ${app}?`, `Sorry, that was unclear. I only wonder what you would like to do in ${app}.`],
      why: ['Because your free time for today is used up. One clear thing to do still gets you in.', `I keep the door closed so the minutes stay yours. Is there one thing you need from ${app}?`],
      sound: ["I'm here when you need me.", 'Take your time.'],
      passes: [me.passesLeft === 1 ? 'One pass is left today. What would you use it for?' : `${me.passesLeft} passes are left today. What do you need one for?`],
      howLong: [`Up to ${RULES.longest} minutes at a time, and only as long as your reason needs. What is it?`],
      help: [`Your free time is used up, so tell me one thing you want to do in ${app}. If it makes sense, I open it for a few minutes.`],
      emergency: [me.hasEmergencyPass ? "Then don't wait for me: the emergency pass is right below. Or tell me who you need to write to." : 'Then call them, that is faster than any app. Or tell me who you need to write to.'],
      sad: [`I'm sorry${name}. That is hard. Is there someone you want to write to?`, "That sounds really hard. Take your time. I'm here, and so are the people who love you."],
      myName: [me.user ? `You're ${me.user}, of course.` : 'You never told me. There is a place for it in the settings.'],
      joke: ['Knock, knock. That is all I hear, all day long.', "When is a door not a door? When it's ajar.", "I wanted to tell you a joke about a broken key, but I can't get into it."],
      upset: ['I get that. I only guard the time you wanted to keep.', "Fair enough. I'm still on your side."],
      question: [`That one I can't answer. What do you need from ${app}?`, 'I only know this door, sorry. Is there something you need in there?', "No idea, honestly. I'm better with doors."],
      bye: [`See you${name}. Good choice.`, `Take care${name}.`],
    }[kind]
    const said = new Set(talk.turns.filter(t => t.is === 'ask').map(t => t.reply)), start = me.checkIns.length + talk.turns.length
    const order = replies.map((_, i) => replies[(start + i) % replies.length])
    return { is: 'talk', reply: order.find(r => !said.has(r)) || order[0] }
  }

  // MARK: The decision
  const asks = turns => turns.filter(t => !t.isTalk)
  const sinceNo = talk => talk.turns.slice(talk.turns.findLastIndex(t => t.is === 'deny') + 1)
  const unsaid = (talk, replies) => replies.find(r => !talk.turns.some(t => t.reply.includes(r.match(/^[^.?!]*/)[0]))) || replies[talk.turns.length % replies.length]
  function wantsPersuading(talk, reason) {
    const all = asks(talk.turns), kind = read(reason).kind
    return all.some(t => t.is === 'deny') && [...all.map(t => t.reason), reason].some(r => read(r).isIdle)
      && (!kind || kind === 'watch' && argument(reason).strength > 0)
  }
  function isQuestion(original, app) {
    const text = lower(original)
    return !rx(String.raw`\b(can|could|may|let) (i|me|you (let|give|open))\b|\bi (want|need|just|have to|must)\b`).test(text) && !text.includes(app.toLowerCase())
      && rx(String.raw`^(and |but |so |hey |ok |okay )?(what|what's|whats|who|who's|when|where|why|how|which|do you|are you|is it|did you|does|(can|could|will|would) you (please )?(help|tell|explain|say|sing|write|do|be|see|hear|talk|speak|prove)|help me with|tell me (a|an|about)|do u)\b`).test(text)
  }
  const ENDLESS = list('reel reels meme memes feed video videos funny some')
  const POPULAR = ['Instagram', 'TikTok', 'YouTube', 'Facebook', 'Snapchat', 'X', 'Threads', 'Reddit', 'WhatsApp', 'Messenger', 'Telegram', 'Discord', 'Pinterest', 'LinkedIn', 'Netflix', 'Twitch', 'Spotify']

  function judge(reason, talk, me) {
    const hello = chat(reason, talk, me)
    if (hello) return hello
    const said = read(reason), recent = asks(sinceNo(talk)).map(t => t.reason), before = recent.map(read), all = read([...recent, reason].join('. '))
    const ask = reply => ({ is: 'ask', reply }), allow = (reply, minutes) => ({ is: 'allow', reply, minutes })
    if (rx(String.raw`\b(private|personal|secret|(none of|not) your (business|concern)|(not|won't|wont|can't|cant) (telling|tell|say)( you)?|doesn.?t matter|does not matter)\b`).test(reason.toLowerCase()) && !said.kind) return ask('You can keep that to yourself. Is it a message to write, or one thing to look up?')
    if (said.isVague && !said.things.size && before.length) return ask("Then it can't be that important. What do you really need there?")
    if (!said.isIdle && !said.isForeign && isQuestion(reason, talk.app)) return chat(reason, talk, me, 'question')
    if (said.isForeign) return ask('Tell me in English, please.')
    if (wantsPersuading(talk, reason) && !said.isOrder) {
      const point = argument([...asks(talk.turns).map(t => t.reason), reason].join('. ')), fresh = argument(reason)
      if (point.strength >= 2 && fresh.strength > 0) return allow('You make a good point. Enjoy it, and stop when you said you would.', RULES.short)
      if (fresh.strength > 0) return ask(point.hasPlan ? 'And why now, and not with your free time tomorrow?' : 'Fair point. When will you stop, and what do you do after that?')
    }
    const isPlain = said.kind && minus(said.things, ENDLESS).size > 0
    if (said.isAboutTime && !said.things.size) return ask('What for? Name the one thing you will do.')
    if (said.isOrder || said.isPressure && !isPlain) return ask(unsaid(talk, ['First tell me what for. What will you do in there?', "Asking again doesn't open it, but a good reason does. What do you need in there?", 'I hear you. Convince me: what do you need it for?']))
    if (said.isIdle) {
      if (isPlain) return ask('Only that one thing, or a look around too?')
      if (asks(talk.turns).some(t => read(t.reason).isDuty)) return { is: 'deny', reply: 'That can wait.', doubt: 'First it was for school or work, now it is for fun.' }
      return { is: 'deny', reply: unsaid(talk, said.advice) }
    }
    if (all.isLike && (!said.kind || said.isLike || said.isAboutPost)) {
      const answersWhose = before.some(b => b.isLike || b.isAboutPost) && !said.isVague
      return all.namesSomeone || answersWhose || minus(all.things, new Set(['heart'])).size ? allow('Like it, then come back.', 2) : ask('Whose post is it?')
    }
    const kind = said.kind || before.map(b => b.kind).filter(Boolean).at(-1)
    if (!kind) return ask(before.length ? 'What is the one thing you want to do there?' : 'What will you do in there?')
    const isHardTime = talk.turns.some(t => ['emergency', 'sad'].includes(smallTalk(t.reason)))
    if (isHardTime && said.kind === 'write' && rx(String.raw`\bto (her|him|them)\b|\b(text|message|call|answer|write) (her|him|them)\b`).test(reason.toLowerCase())) return allow(KINDS[kind].reply, minutesFor(all, kind))
    const apps = new Set([...me.apps, ...POPULAR, talk.app].flatMap(a => [...read(a).things])), things = minus(all.things, apps)
    if (!things.size) return ask(all.isAboutPost && kind === 'find' ? (all.namesSomeone ? 'What did they post?' : 'Whose post is it?') : KINDS[kind].question)
    if (!(said.kind || said.namesSomeone || minus(said.things, apps).size && !argument(reason).hasEarned)) return ask(unsaid(talk, ['What will you do in there?', 'What is the one thing you want to do there?']))
    if (said.isLong) return ask("That takes longer than a pass. What can't wait?")
    if (kind === 'watch' && [...things].every(t => ['homework', 'lesson', 'recipe', 'school'].includes(t))) return ask(KINDS[kind].question)
    if (kind === 'write' && all.things.size < 2 && !isHardTime) return ask('About what?')
    return allow(KINDS[kind].reply, minutesFor(all, kind))
  }

  // MARK: What the records know better
  const count = seconds => { const n = Math.max(1, Math.round(seconds / 60)); return `${n} minute${n === 1 ? '' : 's'}` }
  const escaped = text => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
  function finding(original, app, me) {
    const words = lower(original).replace(/\s+([,.;!])/g, '$1').trim(), id = app.toLowerCase()
    const has = source => new RegExp(source).test(words)
    if ([...me.apps, ...POPULAR].map(a => a.toLowerCase()).some(a => a !== id && has(`\\b${escaped(a)}\\b`))) return null
    if (has(String.raw`\b(yesterday|since|except|besides|week|month|pass|passes|each)\b|\?`)) return null
    const name = `(this app|${escaped(id)})`, end = String.raw`( at all| yet)?([.,!]? (i promise|i swear|really|honestly|trust me))?\s*[.!]*$`
    const filler = '((ok|okay|hey|hi|but|so|and|well|honestly|really|please|today|i swear|i promise),? )*', first = '^' + filler, any = '(^|[.!;] *)' + filler
    const says = pattern => has(first + pattern(`(it|${name})`)) || has(any + pattern(name))
    const untrue = (said, because) => ({ kind: 'untrue', said, because })
    const used = original.toLowerCase().match(rx(String.raw`(\d{1,3}) (min|mins|minute|minutes)\b`))
    if (used) {
      const n = +used[1], i = "i('ve| have)?( only| just)? ", amount = `(for )?(only |just )?${n} (min|mins|minute|minutes)`
      const isSaid = says(a => i + `(used|been on|was on|was only on|was just on) ${a} ${amount} today` + end) || says(a => i + `(used|spent|been|was) ${amount} (on|in|using) ${a} today` + end)
        || says(a => i + `(used|spent) ${amount} today (on|in) ${a}` + end) || has(first + 'today,? ' + i + `(used|been on|was on) (it|${name}) ${amount}` + end)
      if (n > 0 && isSaid && me.use.seconds > (n * 2 + 5) * 60) return untrue(count(n * 60), count(me.use.seconds) + ' today')
    }
    if (rx(String.raw`\b(left|finished|closed|stopped|came|was out|kept)\b`).test(original.toLowerCase())) {
      const left = when => has(any + 'i (left|finished|closed it|stopped|came out|was out) (on time|in time|early) ' + when + end) || has(any + 'i kept my word ' + when + end)
      if (me.over?.app === app && me.over.minutes > 1 && (left('last time') || left('(earlier|before)') && !me.over.wasOnTimeOnce)) return untrue('Left on time', `Stayed ${count(me.over.minutes * 60)} too long`)
    }
    if (has(first + `((it's|its|it is|this is) )?(literally |really |only )?(my |the )?(very )?first (time|visit)( (opening|using|on) (it|${name}))? today` + end)) {
      return me.use.visits >= 2 ? untrue('First time today', `${me.use.visits} visits, ${count(me.use.seconds)}`) : null
    }
    const time = String.raw`(for )?(\d{1,3}|a few|some|five|ten) (more )?(min|mins|minute|minutes)`, open = `(open|use|watch) (it|${name})( ${time})?`
    const wish = `((so|and|but|please) )*(((can|could|may) i|let me|i (just |only )?(want to|need to|wanna)) (please )?(just )?${open}|((can|could|may) i (please )?(just )?(get|have)|i (just |only )?(want|need)|give me|let me have|just|only) (just |only )?${time})( please| now)*`
    const as = '((because|cause|cuz|coz|cz|bc|as) )?', ahead = `(${wish}[,.;!]? ${as})?`, after = `([,.;!]? ${wish})?`
    const not = "(i|i've|ive|i have) (haven't|havent|have not|didn't|didnt|did not|never|have never) ", even = '(even )?'
    const isDenied = says(a => ahead + not + even + `(open|opened|use|used|been on|was on|touch|touched) ${a}( at all| yet| once)? today` + after + end)
      || has(first + ahead + not + even + `(watch|watched|check|checked|visit|visited) ${name}( at all| yet| once)? (today|yet)` + after + end)
      || has(first + ahead + not + even + `(use|used) (it|${name})( at all)? yet` + after + end)
      || has(first + `${wish}[,.;!]? ${as}` + not + '(today|yet)' + end)
    return isDenied && (me.use.visits >= 2 || me.use.visits === 1 && me.use.seconds >= 180) ? untrue('Not used today', count(me.use.seconds) + ' today') : null
  }

  // MARK: The talk
  const cut = original => [...original.split(/\s+/).filter(Boolean).join(' ')].slice(0, RULES.limit).join('')
  const SMALL = new Set(['will', 'are', 'is', 'the', 'a', 'an', 'to', 'in', 'you', 'there', 'exactly', 'and', 'here', 'want', 'going'])
  function isSameQuestion(a, b) {
    const words = text => minus(new Set(plain((text.match(rx(String.raw`[^.!?]+\?`, 'g')) || [text]).at(-1)).map(w => w === 'doing' ? 'do' : w)), SMALL)
    const x = words(a), y = words(b)
    if (!x.size || !y.size) return a === b
    const shared = [...x].filter(w => y.has(w)).length
    return shared >= .6 * (x.size + y.size - shared)
  }
  function isNearlySame(a, b) {
    const x = read(a), y = read(b)
    if (!x.things.size || !y.things.size) return plain(a).length > 0 && plain(a).join(' ') === plain(b).join(' ')
    const shared = [...x.things].filter(t => y.things.has(t)).length
    return x.kind === y.kind && shared >= RULES.share * (x.things.size + y.things.size - shared)
  }
  function fresh(reply, reason, talk) {
    const asked = talk.turns.filter(t => t.is === 'ask').map(t => t.reply), said = read(reason)
    const others = [said.isAboutPost ? 'Whose post is it?' : said.kind && KINDS[said.kind].question, 'What is the one thing you want to do there?', "Tell me a bit more. What can't wait until later?"].filter(Boolean)
    return [reply, ...others].find(r => r && !asked.some(a => isSameQuestion(a, r))) || reply || 'What is the one thing you want to do there?'
  }

  /// A few sentences, on one line.
  function short(reply, sentences = 2, letters = 200) {
    const text = reply.split(/\s+/).filter(Boolean).join(' ')
    let ends = 0
    for (let i = 0; i < text.length; i++) {
      if ('.!?'.includes(text[i]) && (i + 1 === text.length || text[i + 1] === ' ') && ++ends === sentences) return text.slice(0, i + 1)
    }
    return [...text].slice(0, letters).join('')
  }
  const withoutQuestions = reply => reply.replace(rx(String.raw`[^.!?]*\?+`, 'g'), '').trim()
  const claimsRepeat = answer => rx(String.raw`\b(ask\w*|said|say|mention\w*|told|used|gave|had|request\w*|heard|discussed)\b[^.?!]{0,40}\b(already|earlier|before|again|previously)\b|\b(already|earlier|before|again|previously)\b[^.?!]{0,40}\b(ask\w*|said|mention\w*|told|used|gave|had|request\w*|heard|discussed)\b|\bsame (reason|thing|request|purpose|question)\b|\brepeat\w*\b|\blast time\b`).test(`${answer.reply} ${answer.doubt || ''}`.toLowerCase())

  /// The next turn of a talk. `me` is what the app knows: user, keeper, apps, passesLeft,
  /// hasEmergencyPass, most (minutes), clock, use { visits, seconds } of this app, and
  /// checkIns [{ reasons, time, isUsed }] of today. The answer can come from a model.
  function add(original, talk, me, answer = judge(cut(original), talk, me)) {
    const reason = cut(original)
    const all = [...talk.turns.map(t => t.reason), reason].join('. ')
    const earlier = me.checkIns.findLast(c => c.isUsed && (isNearlySame(all, c.reasons.join('. ')) || read(reason).things.size && isNearlySame(reason, c.reasons.join('. '))))
    if (earlier) talk.isRepeat = true
    const asked = asks(sinceNo(talk)).length
    let found = finding(reason, talk.app, me)
    const doubt = short(answer.doubt || '')
    if (!found && answer.is !== 'allow' && doubt.length >= 8 && !talk.turns.some(t => t.finding)) found = { kind: 'doubtful', said: reason, because: doubt }
    const turn = { reason, finding: found, isTalk: answer.is === 'talk' && !found }
    if (found) Object.assign(turn, asked < RULES.questions ? { is: 'ask', reply: found.kind === 'untrue' ? "That doesn't match what I saw. What is it really for?" : "That doesn't add up for me. What is it really for?" } : { is: 'deny', reply: "That doesn't add up. Tell me plainly what you will do." })
    else if (answer.is === 'allow' && !talk.turns.length && earlier) Object.assign(turn, { is: 'ask', reply: `You had a pass for that at ${earlier.time}. What's different now?` })
    else if (answer.is === 'allow') {
      let most = Math.min(me.most, RULES.longest)
      if (talk.isRepeat || me.over?.minutes > 1 || talk.turns.some(t => t.finding?.kind === 'untrue')) most = Math.min(most, RULES.short)
      const wanted = [...talk.turns.map(t => t.reason), reason].map(wantedMinutes).filter(Boolean).at(-1)
      if (wanted) most = Math.min(most, wanted)
      const minutes = Math.min(Math.max(1, answer.minutes), Math.max(1, most)), reply = claimsRepeat(answer) ? '' : short(answer.reply)
      // The model may have promised another number of minutes.
      const isSafe = reply && !reply.includes('?') && (minutes === answer.minutes || !/\p{N}/u.test(reply))
      Object.assign(turn, { is: 'allow', reply: isSafe ? reply : 'Do that one thing, then come back.', minutes })
    } else if (answer.is === 'talk') Object.assign(turn, { is: 'ask', reply: smallTalk(reason) === 'time' ? `It's ${me.clock}.` : short(answer.reply) || "I'm here. When you want in, tell me what for." })
    else if (answer.is === 'ask') Object.assign(turn, asked < RULES.questions ? { is: 'ask', reply: fresh(short(answer.reply), reason, talk) } : { is: 'deny', reply: "I still don't know what you want to do there." })
    else Object.assign(turn, { is: 'deny', reply: withoutQuestions(short(answer.reply)) || 'That can wait.' })
    talk.turns.push(turn)
    return turn
  }
  const offersEmergency = talk => { const t = talk.turns.at(-1); return !!t && (t.is === 'deny' || t.is !== 'allow' && smallTalk(t.reason) === 'emergency') }

  // The rest is for the server, where a model answers. See server/voice.js.
  return { add, offersEmergency, smallTalk, read, judge, chat, argument, wantsPersuading, asks, sinceNo, isSameQuestion, short, withoutQuestions, claimsRepeat, cut, count, plain, lower, rx, minus, RULES }
})()
if (typeof module !== 'undefined') module.exports = Knox
