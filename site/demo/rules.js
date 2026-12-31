'use strict'
// A small copy of the rules in Core/Sources/CoachCore. All times are minutes.
const DAY = 1440
const APPS = ['Instagram', 'TikTok', 'YouTube', 'Facebook', 'Snapchat', 'X', 'Reddit', 'WhatsApp', 'Netflix']
const state = {
  isSetUp: false, user: '', keeper: 'Knox', apps: ['Instagram', 'TikTok', 'YouTube'], free: 120, nextFree: null, raisedOn: null,
  night: [1350, 390], nextNight: null, sounds: true, week: null, xp: 0, seen: 1, late: Infinity, place: 'hills', asked: 0, early: Infinity, costume: '', costumes: [], coins: 0, spent: 0, perfect: 0, now: 12 * 60,
  used: 0, passes: [], emergency: false, visits: {}, reasons: [], day: 0, opened: false, closed: false,
}

const clockOf = t => ((t % DAY) + DAY) % DAY
const isNight = (t = state.now) => { const m = clockOf(t), [a, b] = state.night; return a < b ? m >= a && m < b : m >= a || m < b }
const dayOf = t => Math.floor((t - state.night[1]) / DAY)
const until = m => { const d = clockOf(m - clockOf(state.now)); return state.now + (d || DAY) }

function gate() {
  const s = state, last = s.passes.at(-1)
  if (last && s.now < last.end) return { is: 'running', pass: last, left: last.end - s.now }
  if (!s.isSetUp) return { is: 'free', left: 120 }
  if (isNight()) return { is: 'bedtime', until: until(s.night[1]) }
  const limit = challengeLimit(), rests = s.week?.is === 'mornings' ? s.now - sinceMorning() + s.week.goal.evening : until(s.night[1])
  if (s.free - s.used >= .33) return limit < .33 ? { is: 'held', until: rests } : { is: 'free', left: Math.min(limit, s.free - s.used) }
  const normal = s.passes.filter(p => !p.emergency)
  if (normal.length >= 3) return { is: 'done', until: until(s.night[1]) }
  const wait = normal.length ? normal.at(-1).end + 15 : 0
  if (wait > s.now) return { is: wait < until(s.night[0]) ? 'waiting' : 'done', until: wait < until(s.night[0]) ? wait : until(s.night[1]) }
  const most = Math.min(10, Math.floor(until(s.night[0]) - s.now), Math.max(0, Math.floor(limit)))
  if (atRisk() && (limit < 1 || (s.week.is === 'fewer' && normal.length >= s.week.goal.passes))) return { is: 'held', until: rests }
  return most > 0 ? { is: 'open', most } : { is: 'bedtime', until: until(s.night[1]) }
}

const sinceMorning = () => (clockOf(state.now) - state.night[1] + DAY) % DAY
/// The challenge that can still be broken today.
const atRisk = () => state.week && !state.week.isOver && !state.week.waits && isGood(state.week)
/// Minutes until an open app breaks the challenge.
function challengeLimit() {
  if (!atRisk()) return Infinity
  const { is, goal } = state.week
  return { lighter: () => Math.max(0, goal.minutes - usedToday()), evenings: () => Math.max(0, until(state.night[0]) - state.now - goal.evening), mornings: () => sinceMorning() < goal.evening ? 0 : Infinity, fewer: () => Infinity }[is]()
}
/// Three to choose from, and others every week. Never two of a kind, never all gentle or all demanding.
function offers() {
  const turn = Math.max(0, Math.floor(state.day / 7)), more = [1, 2, 4, 3, 5, 6][turn % 6]
  return Object.keys(CHALLENGES).filter((_, i) => i !== (turn + 3) % 4).map((id, i) => ({ id, hard: !!(more & (1 << i)) })).sort((a, b) => pay(a.id, nextGoal(a.hard), a.hard) - pay(b.id, nextGoal(b.hard), b.hard))
}
/// One challenge a week, also for those who left it.
const daysToNext = () => Math.max(0, (state.nextWeek ?? -Infinity) - state.day)
function giveUp() { state.nextWeek = state.day + 7 - state.week.days.length; state.week = null }
/// What the challenge can still bring, in good days.
const stake = () => { const left = 7 - state.week.days.length; return state.week.days.every(Boolean) ? left + 3 : left }
/// Every fifth level asks for 15 minutes less, down to half an hour.
const less = () => Math.floor(level() / 5) * 5 > state.asked && state.free > 30 ? Math.max(30, state.free - 15) : 0
function answerLess(isYes) { const minutes = less(); if (!minutes) return; state.asked = level(); if (isYes) { state.xp += 100; setFree(minutes) } }

/// What the challenges ask for. With much free time there is more to give up.
function nextGoal(isHard) {
  const free = state.free, isMuch = free > 240
  return { minutes: Math.max(10, Math.floor(free * ((isMuch ? 70 : free > 60 ? 80 : 90) - (isHard ? 20 : 0)) / 100 / 5) * 5), passes: isHard ? 0 : 1, evening: (isMuch ? 120 : 60) + (isHard ? 60 : 0) }
}
const CHALLENGES = {
  lighter: { name: 'Lighter week', more: 'Feather week', rule: g => `At most ${hours(g.minutes)} a day in your apps` },
  fewer: { name: 'Knock less', more: 'No knocks', rule: g => g.passes ? 'At most 1 pass a day' : 'Only your free time, no passes' },
  evenings: { name: 'Calm evenings', more: 'Long evenings', rule: g => `No app in the last ${g.evening === 60 ? 'hour' : hours(g.evening)} before bedtime` },
  mornings: { name: 'Quiet mornings', more: 'Slow mornings', rule: g => `No app in the first ${g.evening === 60 ? 'hour' : hours(g.evening)} of the day` },
}
const usedToday = () => Object.values(state.visits).reduce((sum, v) => sum + v.minutes, 0)
const isGood = ({ is, goal }) => !state.emergency && { lighter: () => usedToday() <= goal.minutes + 1, fewer: () => state.passes.length <= goal.passes, evenings: () => state.late >= goal.evening, mornings: () => state.early >= goal.evening }[is]()
/// Half the screen time earns double. Every 100 are a level.
const worth = (is, goal, isHard) => Math.floor(Math.min(40, Math.max(5, Math.floor(2400 / (is === 'lighter' ? Math.min(goal.minutes, mostToday()) : mostToday())))) * (isHard ? 1.5 : 1))
const level = () => 1 + Math.floor(state.xp / 100)
/// One coin for five experience, up to the end of the path. With those of the levels, that is
/// the price of the whole wardrobe, to the last coin.
const xpCoins = xp => Math.floor(Math.min(xp, 3900) / 5)
const prize = (more, and) => `${more} XP${pay(more) ? and + plural(pay(more), 'coin') : ''}`
const pay = more => xpCoins(state.xp + more) - xpCoins(state.xp)
/// Every level that was reached brings coins too.
const coins = () => { let sum = xpCoins(state.xp) - state.spent; for (let n = 2; n <= level(); n++) sum += levelCoins(n); return sum }
const canBuy = id => { const rank = RANKS[COSTUMES[id].rank]; return !state.costumes.includes(id) && rank.level <= level() && rank.price <= coins() }
function buy(id) { if (canBuy(id)) { state.spent += RANKS[COSTUMES[id].rank].price; state.costumes.push(id); state.costume = id } }
function startWeek(is, isHard = false) {
  state.week = { is, isHard, goal: nextGoal(isHard), days: [], xp: 0, coins: 0 }
  state.week.waits = !isGood(state.week)
}
/// Starts a new day when it is time. The one before counts for the challenge.
function advance() {
  const s = state
  if (!s.isSetUp || dayOf(s.now) <= s.day) return
  if (s.week && !s.week.isOver) {
    const w = s.week
    if (!w.waits) {
      const good = isGood(w)
      w.days.push(good)
      w.isOver = w.days.length === 7
      const isPerfect = w.isOver && w.days.every(Boolean), times = !good ? 0 : isPerfect ? 4 : 1, xp = worth(w.is, w.goal, w.isHard) * times, paid = pay(xp)
      s.xp += xp; w.xp += xp; w.coins += paid
      if (isPerfect) s.perfect++
    }
    w.waits = false
  }
  if (s.nextNight) s.night = s.nextNight
  if (s.nextFree) s.free = s.nextFree
  Object.assign(s, { nextNight: null, nextFree: null, loweredFrom: null, used: 0, passes: [], emergency: false, late: Infinity, early: Infinity, visits: {}, reasons: [], day: dayOf(s.now) })
}

function setFree(minutes) {
  const s = state
  if (s.isSetUp && minutes <= mostToday()) s.loweredFrom = mostToday()
  if (!s.isSetUp || minutes <= mostToday()) { if (minutes < s.free || !s.isSetUp) s.nextFree = null; s.free = minutes } else if (mostFree() > mostToday()) { s.nextFree = mostToday() + 15; s.raisedOn = s.day }
}
const mostFree = () => !state.isSetUp ? 480 : state.raisedOn !== null && state.day - state.raisedOn < 7 ? mostToday() : Math.min(480, mostToday() + 15)
const mostToday = () => Math.max(state.free, state.loweredFrom || 0)

// MARK: The gatekeeper of this demo. In the app, the model on the phone reads the reason.

const has = (text, words) => new RegExp(`\\b(${words})\\b`).test(text)
const keywords = text => new Set((text.match(/[a-z]{4,}/g) || []).filter(w => !has(w, 'just|want|need|with|that|this|from|about|some|have|only|quick|quickly|minutes|please|really')))

/// "Hi" gets a hello, and it is not one of the two questions.
function smallTalk(reason, talk) {
  const text = reason.toLowerCase().replace(/’/g, "'").replace(/[^a-z' ]/g, ' ').replace(/\b(there|buddy|bro|friend|again|knox)\b/g, ' ').trim().replace(/\s+/g, ' ')
  const name = state.user ? ', ' + state.user : '', hi = '(?:hi+|he+y+|hello+|yo|salam|good (?:morning|afternoon|evening))'
  const say = list => { const said = talk.turns.map(t => t.reply), at = state.reasons.length + talk.turns.length, order = list.map((_, i) => list[(at + i) % list.length]); return { is: 'ask', small: true, reply: order.find(r => !said.includes(r)) || order[0] } }
  if (new RegExp(`^${hi}$`).test(text)) return say([`Hi${name}. What do you need from ${talk.app}?`, `Hello${name}. Good to see you. What's the plan?`, `Hey${name}. What brings you to ${talk.app}?`])
  if (new RegExp(`^(?:${hi} )?(?:how are you|how's it going|what's up|whats up)(?: today)?$`).test(text)) return say(["I'm well, thanks for asking. What can I do for you?", `All quiet at the door. What brings you to ${talk.app}?`])
  if (new RegExp(`^(?:${hi} )?(?:who|what) are you$`).test(text)) return say([`I'm ${state.keeper}. I guard this door, so your time stays yours.`])
  if (/^(thanks|thank you|thx)$/.test(text)) return say([`Any time${name}.`, `You're welcome${name}.`])
}

/// One answer to a reason: { is: 'allow' | 'ask' | 'deny', minutes, reply, finding }.
function judge(reason, talk) {
  const text = ' ' + reason.toLowerCase().replace(/’/g, "'") + ' '
  // Only a yes ends the talk. After a no, the questions start again.
  const asked = talk.turns.length - 1 - talk.turns.findLastIndex(t => t.is === 'deny') - talk.turns.slice(talk.turns.findLastIndex(t => t.is === 'deny') + 1).filter(t => t.small).length
  const hello = smallTalk(reason, talk); if (hello) return hello
  const use = state.visits[talk.app] || { count: 0, minutes: 0 }
  const mustDecide = asked >= 2
  const wasUntrue = talk.turns.some(t => t.finding?.kind === 'untrue')
  const amount = Math.max(1, Math.round(use.minutes))
  let finding = null
  // Only the plain sentence counts, so an honest one is never taken for it.
  const it = `(?:it|${talk.app.toLowerCase()})`, end = '(?: at all)?(?:[.,!]? (?:i promise|i swear))?\\s*[.!]*$', plain = text.trim()
  const isFirst = new RegExp(`^(?:(?:it's|its|it is|this is) )?(?:my |the )?first time today${end}|^i (?:haven't|have not|didn't|did not) (?:open|opened|use|used|watch|watched|been on) ${it}(?: yet)?(?: today| yet)(?:[,.]? i (?:just )?(?:want|need) (?:just )?\\d+ min(?:ute)?s?)?${end}`).test(plain)
  const said = plain.match(new RegExp(`^i(?:'ve| have)?(?: only| just)? (?:(?:used|been on|was on) ${it} (?:for )?(?:only )?(\\d+)|spent (?:only )?(\\d+)) min(?:ute)?s?(?: on ${it})? today${end}`))
  const number = said ? Number(said[1] || said[2]) : 0
  if (isFirst && use.count >= 2) {
    finding = { kind: 'untrue', said: 'First time today', because: `${use.count} visits, ${plural(amount, 'minute')}` }
  } else if (number && use.minutes > number * 2 + 5) {
    finding = { kind: 'untrue', said: plural(number, 'minute'), because: `${plural(amount, 'minute')} today` }
  } else if (!talk.turns.some(t => t.finding) && asked && has(text, 'party|funny|memes?|fun|scroll') && talk.turns.some(t => has(t.reason.toLowerCase(), 'homework|work|school|teacher'))) {
    finding = { kind: 'doubtful', because: 'First it was for work, and now it is for fun.' }
  } else if (!talk.turns.some(t => t.finding) && has(text, 'swear|promise|trust me') && !has(text, PURPOSE)) {
    finding = { kind: 'doubtful', because: "You promise a lot, but you don't say what for." }
  }
  if (finding) return mustDecide ? { is: 'deny', reply: "That doesn't add up. Tell me plainly what you will do.", finding } : { is: 'ask', reply: (finding.kind === 'untrue' ? "That doesn't match what I saw." : "That doesn't add up for me.") + ' What is it really for?', finding }
  const most = Math.min(gate().most || 1, wasUntrue ? 5 : 10)
  const allow = (minutes, reply) => ({ is: 'allow', minutes: Math.min(minutes, most), reply })
  const ask = reply => mustDecide ? { is: 'deny', reply: 'I still don\'t know what you want to do there.' } : { is: 'ask', reply }

  const words = keywords(text)
  const same = state.reasons.find(r => { const both = [...keywords(r.toLowerCase())].filter(w => words.has(w)).length; return both >= 2 || (both && both === words.size) })
  if (same && !has(text, 'new|again|answered|another|now|second|different')) return ask('You already went in for that today. What is new?')
  if (has(text, 'bored|boring|boredom|scroll|scrolling|kill time|no reason|whatever|dunno') || /^\s*(just )?(because|nothing)\s*$/.test(text)) return { is: 'deny', reply: 'Boredom passes on its own. Try the window first.' }
  // What others posted is there to be seen.
  if (has(text, 'posted|shared|uploaded') && !has(text, 'everyone|people|anyone|they') && text.trim().split(/\s+/).length >= 5) return allow(4, 'Have a look, then come back.')
  // A post to look at, not one to publish.
  if (/\b(see|check|look at|view|read)\b.*\bposts?\b/.test(text)) {
    const names = [...words].filter(w => !has(w, 'posts?|check|look|view|read|friends?|freinds?|what'))
    return names.length ? allow(4, 'Have a look, then come back.') : ask('Whose post is it?')
  }
  if (has(text, PURPOSE) && text.trim().split(/\s+/).length >= 3) {
    if (has(text, 'watch|learn|tutorial|lesson|recipe|class|lecture|homework')) return allow(9, 'Watch that one thing, then come back.')
    if (has(text, 'post|upload|share')) return allow(6, 'Post it, and leave the likes for later.')
    if (has(text, 'reply|answer|message|text|tell|write|call|ask')) return allow(4, 'Reply, then come back.')
    return allow(5, 'Do that one thing, then come back.')
  }
  if (has(text, 'check|look|see|quick|quickly|second')) return ask('What do you want to look at?')
  if (asked && text.trim().split(/\s+/).length >= 4) return allow(4, 'All right. Only that.')
  return ask(asked ? 'And what will be done when you come out?' : 'What will you do in there?')
}
const PURPOSE = 'reply|answer|message|text|tell|write|call|ask|send|post|upload|share|find|address|order|buy|book|watch|learn|tutorial|lesson|recipe|class|lecture|homework|ticket|tickets|appointment|directions'

const plural = (n, word, more) => `${n} ${n === 1 ? word : more || word + 's'}`
const hours = m => [m >= 60 && `${Math.floor(m / 60)} h`, (m % 60 || m < 60) && `${m % 60} min`].filter(Boolean).join(' ')
const clock = t => { const m = Math.floor(clockOf(t) + 1e-6); return `${Math.floor(m / 60) % 12 || 12}:${String(m % 60).padStart(2, '0')} ${m < 720 ? 'AM' : 'PM'}` }
if (typeof module !== 'undefined') module.exports = { startWeek, state, gate, advance, judge, setFree, mostFree, hours, clock, isNight, until }
