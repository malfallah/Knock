'use strict'
// The day, the challenges and the rewards, like in Core/Sources/CoachCore. All times are minutes.
const DAY = 1440
const APPS = ['Instagram', 'TikTok', 'YouTube', 'Facebook', 'Snapchat', 'X', 'Reddit', 'WhatsApp', 'Netflix']
const state = {
  isSetUp: false, user: '', keeper: 'Knox', apps: ['Instagram', 'TikTok', 'YouTube'], free: 120, nextFree: null, raisedOn: null,
  night: [1350, 390], nextNight: null, sounds: true, week: null, xp: 0, seen: 1, late: Infinity, place: 'hills', asked: 0, early: Infinity, costume: '', costumes: [], coins: 0, spent: 0, perfect: 0, now: 12 * 60,
  used: 0, passes: [], emergency: false, visits: {}, day: 0, opened: false, closed: false,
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
  Object.assign(s, { nextNight: null, nextFree: null, loweredFrom: null, used: 0, passes: [], emergency: false, late: Infinity, early: Infinity, visits: {}, day: dayOf(s.now) })
}

function setFree(minutes) {
  const s = state
  if (s.isSetUp && minutes <= mostToday()) s.loweredFrom = mostToday()
  if (!s.isSetUp || minutes <= mostToday()) { if (minutes < s.free || !s.isSetUp) s.nextFree = null; s.free = minutes } else if (mostFree() > mostToday()) { s.nextFree = mostToday() + 15; s.raisedOn = s.day }
}
const mostFree = () => !state.isSetUp ? 480 : state.raisedOn !== null && state.day - state.raisedOn < 7 ? mostToday() : Math.min(480, mostToday() + 15)
const mostToday = () => Math.max(state.free, state.loweredFrom || 0)

// MARK: What Knox knows about the day. What he answers is in knox.js.
function known(name) {
  const use = state.visits[name] || { count: 0, minutes: 0 }, normal = state.passes.filter(p => !p.emergency)
  return {
    user: state.user, keeper: state.keeper, apps: state.apps, passesLeft: 3 - normal.length, hasEmergencyPass: !state.emergency,
    most: gate().most || 1, clock: clock(state.now), date: new Date().toLocaleDateString('en-US', { weekday: 'long', year: 'numeric', month: 'long', day: 'numeric' }), use: { visits: use.count, seconds: use.minutes * 60 },
    checkIns: normal.map(p => ({ reasons: p.reasons || [], time: clock(p.start), app: p.app, minutes: Math.round(p.end - p.start), isUsed: true })),
  }
}

const plural = (n, word, more) => `${n} ${n === 1 ? word : more || word + 's'}`
const hours = m => [m >= 60 && `${Math.floor(m / 60)} h`, (m % 60 || m < 60) && `${m % 60} min`].filter(Boolean).join(' ')
const clock = t => { const m = Math.floor(clockOf(t) + 1e-6); return `${Math.floor(m / 60) % 12 || 12}:${String(m % 60).padStart(2, '0')} ${m < 720 ? 'AM' : 'PM'}` }
if (typeof module !== 'undefined') module.exports = { startWeek, state, gate, advance, known, setFree, mostFree, hours, clock, isNight, until }
