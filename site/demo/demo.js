'use strict'
const $ = (q, from = document) => from.querySelector(q)
const app = $('#app'), overlay = $('#overlay'), sheet = $('#sheet')
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches
const wait = seconds => new Promise(done => setTimeout(done, seconds * 1000))
const safe = text => String(text).replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`)
let place = 'welcome', talk = null, draft = {}, changing = false, inside = null, picked = 0, stayed = false, pause10, shown = '', scrolled = 0, note = ''

if (window.parent !== window) {
  document.body.classList.add('framed')
  document.body.insertAdjacentHTML('beforeend', '<div class="status" aria-hidden="true"><span>9:41</span><i></i></div>')
}

// MARK: Sound. The same files as in the app.
let audio
const buffers = {}
function unlock() {
  if (audio) return audio.state === 'running' || audio.resume()
  audio = new (window.AudioContext || window.webkitAudioContext)()
  for (const name of ['knock', 'rap', 'yes', 'no', 'key', 'open', 'doubt']) {
    buffers[name] = fetch(`../assets/${name}.wav`).then(r => r.arrayBuffer()).then(b => new Promise((yes, no) => audio.decodeAudioData(b, yes, no))).catch(() => null)
  }
}
for (const kind of ['pointerdown', 'touchend', 'click']) addEventListener(kind, unlock, true)
addEventListener('keydown', unlock)
async function play(name) {
  if (!state.sounds || !audio) return
  const buffer = await buffers[name]
  if (!buffer) return
  const source = audio.createBufferSource()
  source.buffer = buffer; source.connect(audio.destination); source.start()
}

// MARK: Pieces
const page = ({ top = '', body, feet = '', dark, clear, center }) => `${clear || ''}<section class="screen ${dark ? 'dark' : ''} ${clear ? 'clear' : ''}">
  <div class="nav">${top}</div><div class="body ${center ? 'center' : ''}">${body}</div><div class="feet">${feet}</div></section>`
const button = (text, act, kind = '', off = false) => `<button type="button" class="big ${kind}" data-act="${act}" ${off ? 'disabled' : ''}>${text}</button>`
const link = (text, act) => `<button type="button" data-act="${act}">${text}</button>`
const row = (title, value, act, note = '') => `<button type="button" class="row" data-act="${act}"><span>${title}${note ? `<small>${note}</small>` : ''}</span><span>${safe(value)}<i aria-hidden="true">›</i></span></button>`
const you = (words, end) => state.user ? `${words}, ${state.user}${end}` : words + end
const levels = () => link(state.seen < level() ? `<span class="new">Level ${level()}</span>` : 'Level ' + level(), 'go:path')
const honor = () => TITLES.findLast(t => t.level <= level())
const bar = () => `<div class="level"><b>Level ${level()}</b><span>${state.xp % 100} of 100 XP</span><i><i style="width:max(12px,${state.xp % 100}%)"></i></i></div>`
const me = (mood, more) => knox(mood, { costume: state.costume, ...more })
const mine = () => ({ place: state.place, visitors: state.perfect })
const view = sun => openKeyhole(sun, mine())
const week = (days, today) => `<div class="week" role="img" aria-label="${plural(days.filter(Boolean).length, 'good day')} of ${days.length} so far">${Array.from({ length: 7 }, (_, i) => `<svg viewBox="40 16 160 236"><path d="${KEYHOLE}" fill="${days[i] ? FOREST : i < days.length ? '#D5D2C6' : FIELD}" ${i === today ? `stroke="${FOREST}" stroke-width="13"` : ''}/>${days[i] ? '<path d="M92 104l20 20 38-42" fill="none" stroke="#fff" stroke-width="15" stroke-linecap="round" stroke-linejoin="round"/>' : ''}</svg>`).join('')}</div>`
const night = pair => `${clock(pair[0])} – ${clock(pair[1])}`
const NAMES = ['Knox', 'Future Self', 'Porter', 'Coach', 'Olive']
const STEPS = ['names', 'apps', 'time', 'night', 'alarm', 'door']

const emergency = kind => state.emergency || !state.apps.length ? '' : kind === 'line' ? button('Emergency pass, 1 left', 'emergency', 'line') : `<button type="button" class="link" data-act="emergency">Emergency pass, 1 left</button>`

// MARK: Screens
const screens = {
  welcome: () => page({
    center: 1,
    body: `<div class="grow"></div><div style="height:min(280px,36vh)">${knox()}</div><div class="grow"></div><h1>Hi, I'm Knox.</h1><p style="font-size:19px;margin-bottom:12px">Your apps are free for a while each day. After that, you knock and tell me why.</p>`,
    feet: button('Start', 'start'),
  }),
  home() {
    const g = gate(), dark = g.is === 'bedtime'
    if (g.is === 'running') return running(g)
    if (g.is === 'held') return held(g)
    const picture = { free: () => view(g.left / state.free), open: () => `<div class="rap" data-act="rap">${me('listening', { lock: 1 })}</div>`, bedtime: () => me('asleep', { tint: '#4A7A5F' }) }[g.is] || (() => me('asleep'))
    const passes = plural(3 - state.passes.filter(p => !p.emergency).length, 'pass', 'passes')
    const [title, detail] = {
      free: () => [hours(Math.ceil(g.left)) + ' left', g.left < state.free - state.used - .01 ? 'Then your challenge closes the door.' : 'Your free time today. No need to knock.'],
      open: () => [passes + ' left', `Knock 3 times on ${safe(state.keeper)}. Up to ${plural(g.most, 'minute')}${passes === '1 pass' ? '' : ' each'}.`],
      waiting: () => ['Closed until ' + clock(g.until), `A short rest between passes. ${passes} left.`],
      done: () => ['Closed until ' + clock(g.until), 'That was enough for today.'],
      bedtime: () => ['Closed until ' + clock(g.until), `${safe(state.keeper)} is asleep. You should be too.`],
    }[g.is]()
    const next = button(state.week && !state.week.isOver ? `${CHALLENGES[state.week.is][state.week.isHard ? 'more' : 'name']}, ${state.week.days.filter(Boolean).length} of 7` : daysToNext() ? `Next challenge in ${plural(daysToNext(), 'day')}` : 'Start a challenge', 'go:challenge', 'soft')
    return page({
      dark, center: 1, top: levels() + link('Settings', 'go:settings'),
      body: `${honor() ? `<p class="rank">${badge(honor())}</p>` : ''}<div class="grow"></div><div style="height:min(300px,38vh)">${picture()}</div>${g.is === 'open' ? '<div class="raps" aria-hidden="true"><i></i><i></i><i></i></div>' : ''}<div class="grow"></div>${state.user ? `<p>Hi ${safe(state.user)}</p>` : ''}<h1>${title}</h1><p style="margin-bottom:10px">${detail}</p>`,
      feet: g.is === 'open' ? button('Or tap here', 'knock', 'soft').replace('<button', '<button aria-label="Knock"') : g.is === 'free' ? next : dark ? emergency('line') : emergency() + next,
    })
  },
  names: () => step('Who is who?', 'In the app, your name never leaves the phone. Here, it never leaves this page.', `
    <label class="label" for="user">Your name</label><input class="input" id="user" maxlength="15" autocomplete="off" placeholder="What should I call you?" value="${safe(draft.user)}">
    <div class="label">Your gatekeeper</div><div class="chips">${NAMES.map(n => `<button type="button" class="chip ${draft.keeper === n ? 'on' : ''}" aria-pressed="${draft.keeper === n}" data-act="keeper:${n}">${n}</button>`).join('')}</div>
    <input class="input" id="keeper" maxlength="15" autocomplete="off" aria-label="Or your own name for the gatekeeper" placeholder="Or your own" style="margin-top:12px" value="${NAMES.includes(draft.keeper) ? '' : safe(draft.keeper)}">`,
  `<div style="height:120px">${knox()}</div>`),
  apps: () => step('Which apps need a door?', '', `<div class="chips" style="margin:14px 0">${state.apps.map(a => `<button type="button" class="chip" aria-label="Remove ${safe(a)}" data-act="drop:${safe(a)}">${safe(a)} <i aria-hidden="true">✕</i></button>`).join('')}</div>
    <form data-form="add"><input class="input" id="other" maxlength="30" autocomplete="off" placeholder="Any app name" aria-label="Any app name" enterkeyhint="done"></form>
    <div style="margin-top:8px">${APPS.filter(a => !state.apps.includes(a)).map(a => `<button type="button" class="row" aria-label="Add ${a}" data-act="add:${a}"><span>${a}</span><span style="color:var(--forest);font-size:24px">+</span></button>`).join('')}</div>`),
  time: () => step('How much time is free each day?', 'For all these apps together. I count, and stay out of your way.', `<div style="height:170px;margin:18px 0 8px">${view(draft.free / 480)}</div>
    <div class="stepper"><button type="button" aria-label="Less" data-act="turn:-15" ${draft.free <= 15 ? 'disabled' : ''}>−</button><b>${hours(draft.free)}</b><button type="button" aria-label="More" data-act="turn:15" ${draft.free >= mostFree() ? 'disabled' : ''}>+</button></div>
    <p style="text-align:center">${!state.isSetUp ? 'Then the door closes, and you get 3 short passes.' : draft.free < state.free ? 'Less counts right away. You can take it back until tomorrow.' : draft.free > state.free && draft.free <= mostToday() ? 'Back to what it was, right away.' : draft.free > state.free ? 'More starts tomorrow.' : state.nextFree ? hours(state.nextFree) + ' from tomorrow.' : mostFree() === state.free ? 'You can add more again in a week.' : 'Less counts right away. More starts tomorrow, 15 minutes at a time, once a week.'}</p>`),
  night() {
    const time = m => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`
    const long = clockOf(draft.night[1] - draft.night[0]), later = state.isSetUp && String(draft.night) !== String(state.night)
    return step('When do you sleep?', 'The door stays shut all night, even with free time left.', `${MOON}<div class="two"><label>Bedtime<input type="time" id="from" value="${time(draft.night[0])}"></label><label>Wake up<input type="time" id="to" value="${time(draft.night[1])}"></label></div>
      <p style="text-align:center">${long < 60 || long > 960 ? 'Choose between 1 and 16 hours.' : `${hours(long)} of quiet${later ? ', from tomorrow. Tonight stays as it is.' : ''}`}</p>`, '', 1)
  },
  alarm: () => step('Let it ring when time is up', 'First comes a notice, then I do. If I can\'t, the alarm rings, also in silent mode.', `${BELL}<p style="text-align:center">The app asks iPhone for alarms here. This page can't, so the demo shows the alarm on the screen.</p>`),
  door: () => step('Hang the door', 'On the iPhone, three automations in Shortcuts tell the app when you open and close these apps, and when your time is up. The app shows the steps and ticks them off once they work.', `<div class="card" style="margin-top:18px">
    <div class="row"><span>When an app opens</span><span style="color:var(--forest)">${state.opened ? '✓' : '–'}</span></div><div class="row"><span>When an app closes</span><span style="color:var(--forest)">${state.closed ? '✓' : '–'}</span></div></div>
    <p>${state.closed ? 'The door works.' : 'Here they are ready. Open an app and close it, and watch the ticks.'}</p><div style="height:16px"></div>${button('Go to the Home Screen', 'phone', 'soft')}`),
  done: () => page({
    body: `<h1 class="step">${safe(you("You're all set", ''))}</h1><p style="margin-bottom:18px">Tap anything to change it.</p><div class="card">
      ${row('Gatekeeper', state.keeper, 'change:names')}${row('Apps', state.apps.join(', '), 'change:apps')}${row('Free time', hours(state.free) + ' a day', 'change:time')}${row('Bedtime', night(state.night), 'change:night')}${row('Alarm', 'On', 'change:alarm')}${row('Door', state.closed ? 'Working' : 'Not tried', 'change:door')}</div>`,
    feet: button('Close the door', 'finish'),
  }),
  settings: () => page({
    top: link('Back', 'go:home'),
    body: `<h1>Settings</h1><div class="hero"><div>${me('listening', { tint: SAND, eye: FOREST, pupil: SAND })}</div><div><b>${safe(state.keeper)}</b>looks after ${plural(state.apps.length, 'app')}${state.user ? ' for ' + safe(state.user) : ''}</div></div>
      <div class="card">${row('Your name', state.user || 'Add it', 'edit:names')}${row('Gatekeeper', state.keeper, 'edit:names')}</div>
      <div class="card">${row('Apps', state.apps.join(', ') || 'None', 'edit:apps')}${row('Free time', hours(state.free) + ' a day', 'edit:time', state.nextFree ? hours(state.nextFree) + ' from tomorrow' : '')}${row('Bedtime', night(state.nextNight || state.night), 'edit:night', state.nextNight ? 'From tomorrow' : '')}</div>
      <div class="card"><div class="row"><span>Sounds<small>Off in silent mode too</small></span><button type="button" class="switch" role="switch" aria-checked="${state.sounds}" aria-label="Sounds" data-act="sounds"></button></div>${row('Alarm', 'On', 'edit:alarm')}${row('Door', 'Working', 'edit:door')}</div>
      <div class="card"><div class="fixed"><div><b>3</b>passes after that</div><div><b>10</b>minutes at most</div><div><b>15</b>minutes between</div><div><b>5</b>in an emergency</div></div><p style="text-align:center;font-size:14px;margin:4px 0 10px">These never change.</p></div>`,
  }),
  challenge() {
    const w = state.week && !state.week.isOver && state.week, top = link('Back', 'go:home') + levels()
    if (!w && daysToNext()) return page({ top, body: `<div class="grow"></div><div style="height:min(230px,30vh)">${me('thinking')}</div><div class="grow"></div><h1>Next one in ${plural(daysToNext(), 'day')}</h1><p>There is one challenge a week, and you left this one. The next one is a fresh start.</p>` })
    if (!w) return page({
      top, body: `<div class="grow"></div><div style="height:min(190px,24vh)">${me()}</div><div class="grow"></div><h1>Pick your week</h1><p style="margin-bottom:12px">One challenge a week. This is what all seven days bring.</p>
        <div class="picks">${offers().map(({ id, hard }, i) => { const goal = nextGoal(hard), on = picked === i; return `<button type="button" class="${on ? 'on' : ''}" aria-pressed="${on}" data-act="pick:${i}"><b>${CHALLENGES[id][hard ? 'more' : 'name']}<small>${worth(id, goal, hard) * 10} XP${pay(worth(id, goal, hard) * 10) ? ` · ${coin}${pay(worth(id, goal, hard) * 10)}` : ''}</small></b>${CHALLENGES[id].rule(goal)}</button>` }).join('')}</div>`,
      feet: button('Start', 'begin'),
    })
    const good = isGood(w), last = w.days.length === 6
    const status = w.waits ? 'Today was used up already, so all seven days are still ahead.' : !good ? 'Today earns nothing.' + (last ? '' : ' Tomorrow is a new day.') : `${w.is === 'lighter' ? hours(Math.floor(usedToday())) + ' so far. ' : ''}Today is worth ${prize(worth(w.is, w.goal, w.isHard), ' and ')}.`
    return page({ top, body: `<div class="grow"></div><div style="height:min(230px,30vh)">${me(w.waits || good ? 'yes' : 'listening')}</div><div class="grow"></div>${week(w.days, w.waits ? -1 : w.days.length)}<h1>${w.waits ? 'It starts tomorrow' : `Day ${w.days.length + 1} of 7`}</h1><p style="color:var(--ink)">${CHALLENGES[w.is].rule(w.goal)}.</p><p>${status}</p>`, feet: link('Leave this challenge', 'go:giveUp') })
  },
  giveUp() {
    const w = state.week, good = w.days.filter(Boolean).length, cost = text => `<li>${text}</li>`
    return page({ center: 1, body: `<div class="grow"></div><div style="height:min(220px,28vh)">${me('no')}</div><div class="grow"></div><h1>Is it worth all this?</h1><ul class="costs">${good ? cost(`Your ${plural(good, 'good day')} of this week end here`) : ''}${cost(`${prize(worth(w.is, w.goal, w.isHard) * stake(), ' and ')} are gone`)}${cost(`No new challenge for ${plural(7 - w.days.length, 'day')}`)}</ul>`, feet: button('No, I stay', 'stay') + link('Yes, I give up', 'breathe') })
  },
  breathe: () => page({ center: 1, body: `<div class="grow"></div><div style="height:min(220px,28vh)">${me('thinking')}</div><div class="grow"></div><h1>Breathe with me</h1><p>Is it a real need, or just a habit? You decide in a moment.</p><p id="breath" class="breath"></p>`, feet: button('No, I stay', 'stay') + link('Leave the challenge', 'gaveUp') }),
  less: () => page({ center: 1, body: `<div class="grow"></div><div style="height:min(250px,32vh)">${me('yes')}</div><div class="grow"></div><h1>Ready for a little less?</h1><p>You have come far with ${hours(state.free)}. Try ${hours(less())} a day.${state.free > 60 ? ' Good days will bring more, too.' : ''}</p><p class="breath">+100 XP</p>`, feet: button(`Yes, ${hours(less())} a day`, 'less:yes') + button('Not now', 'less:no', 'soft') }),
  result() {
    const w = state.week, good = w.days.filter(Boolean).length, isPerfect = good === 7
    const visitor = isPerfect && VISITORS[state.perfect - 1]
    return page({
      center: 1, body: `<div class="grow"></div><div style="height:min(290px,25vh)">${isPerfect ? view(1) : me(good ? 'yes' : 'listening')}</div><div class="grow"></div>${week(w.days)}<h1>${isPerfect ? safe(you('What a week', '!')) : good ? 'Week over' : 'A new week, a new try'}</h1><p style="margin-bottom:10px">${plural(good, 'good day')}, ${w.xp} XP${w.coins ? ', ' + plural(w.coins, 'coin') : ''}.${visitor ? ` And look, ${visitor.name} moved in.` : ''}</p>${bar()}`,
      feet: button('Walk the path', 'seen:path') + button('Next challenge', 'seen:challenge', 'soft'),
    })
  },
  path() {
    const n = level(), next = [...TITLES, ...Object.values(PLACES), ...[3, 8, 13, 18, 23, 28, 33, 38, 40].map(l => ({ level: l, name: levelCoins(l) + ' coins' }))].filter(g => g.level > n).sort((a, b) => a.level - b.level)[0]
    return page({
      top: link('Back', 'go:home') + link('Compare', 'go:card'), body: `<div class="map">${trail(n, state.costume)}</div>`,
      feet: `${note ? `<p class="note" role="status">${note}</p>` : ''}${bar()}<p style="margin-bottom:6px">${next ? `Next: ${next.name}, level ${next.level}` : 'The end of the path. Levels go on.'}</p>${button(`Wardrobe <span class="purse">${coin}${coins()}</span>`, 'go:wardrobe', 'soft').replace('<button', '<button aria-label="Wardrobe"')}`,
    })
  },
  honor: () => page({
    center: 1, body: `<div class="grow"></div><div class="cheer" style="height:min(250px,32vh)">${'<i></i>'.repeat(24)}${me('yes')}</div><div class="grow"></div><p class="grand">${badge(honor())}</p><h1>${safe(you('You earned it', '!'))}</h1><p style="margin-bottom:10px">${honor().praise}</p>`,
    feet: button('Keep going', less() ? 'go:less' : 'go:path'),
  }),
  wardrobe() {
    const mine = (on, name, more, drawing, act, label = name) => `<button type="button" class="${more ? 'shut' : ''}" aria-pressed="${on}" aria-label="${label}" data-act="${act}">${drawing}<b>${name}</b><small>${on ? '✓' : more}</small></button>`
    const suit = id => { const c = COSTUMES[id], has = state.costumes.includes(id); return mine(state.costume === id, c.name, has ? '' : level() < RANKS[c.rank].level ? `Level ${RANKS[c.rank].level}` : coin + RANKS[c.rank].price, knox('listening', { costume: id }), 'try:' + id) }
    const here = VISITORS.slice(0, state.perfect).map(v => v.name)
    return page({
      top: link('Back', 'go:path') + `<span class="purse" aria-label="${plural(coins(), 'coin')}">${coin}${coins()}</span>`, body: `<h1>Wardrobe</h1><p>${state.costumes.length} of ${Object.keys(COSTUMES).length} costumes</p>${note ? `<p class="note" role="status">${note}</p>` : ''}
        ${Object.entries(RANKS).map(([rank, k]) => `<h2><span class="kind" style="background:${k.color}">${k.name}</span>${k.level > level() ? `<small>From level ${k.level}</small>` : ''}</h2><div class="things">${rank === 'common' ? mine(!state.costume, 'Just ' + safe(state.keeper), '', knox(), 'wear:costume:') : ''}${Object.keys(COSTUMES).filter(id => COSTUMES[id].rank === rank).map(suit).join('')}</div>`).join('')}
        <h2>Behind the door</h2><div class="things">${Object.entries(PLACES).map(([id, p]) => mine(state.place === id, p.name, p.level <= level() ? '' : 'Level ' + p.level, openKeyhole(1, { place: id }), 'wear:place:' + id)).join('')}</div>
        <h2>Titles</h2><div class="titles">${TITLES.map(t => `<div class="${t.level <= level() ? '' : 'shut'}">${badge(t)}<small>Level ${t.level}</small></div>`).join('')}</div>
        <p style="padding:14px 0">${here.length ? `In your sky: ${here.join(', ')}. ` : ''}${here.length < 3 ? `A perfect week brings ${here.length ? 'another' : 'a'} visitor.` : ''}</p>`,
    })
  },
  /// One costume, large.
  costume() {
    const c = COSTUMES[shown], k = RANKS[c.rank], has = state.costumes.includes(shown), short = k.price - coins(), isLow = level() < k.level
    return page({
      top: link('Back', 'go:wardrobe') + `<span class="purse" aria-label="${plural(coins(), 'coin')}">${coin}${coins()}</span>`, center: 1,
      body: `<div class="grow"></div><div class="cheer" style="height:min(300px,40vh)">${note === 'new' ? '<i></i>'.repeat(24) : ''}${knox(note === 'new' ? 'yes' : 'listening', { costume: shown })}</div><div class="grow"></div><p><span class="kind" style="background:${k.color}">${k.name}</span></p><h1>${c.name}</h1><p style="margin-bottom:10px">${has ? 'It is yours.' : isLow ? `${k.name} costumes open at level ${k.level}.` : short > 0 ? `${plural(short, 'coin')} to go. A good week brings you closer.` : 'You have enough for it.'}</p>`,
      feet: has ? button('Show it to a friend', 'go:card') + (state.costume === shown ? '' : button('Wear it', 'wear:costume:' + shown, 'soft')) : button(`Buy for <span class="purse">${coin}${k.price}</span>`, 'buy:' + shown, '', !canBuy(shown)).replace('<button', `<button aria-label="Buy for ${k.price} coins"`),
    })
  },
  card() {
    const c = COSTUMES[state.costume], k = c && RANKS[c.rank]
    return page({
      top: link('Back', 'go:path'),
      body: `<div class="grow"></div><div class="brag" style="--rank:${k ? k.color : FOREST}"><b>${safe(state.user || state.keeper)}</b>${honor() ? badge(honor()) : ''}<div>${knox('yes', { costume: state.costume })}</div>${c ? `<b>${c.name}</b><span>${k.name} costume</span>` : ''}<dl><div><dt>${level()}</dt><dd>Level</dd></div><div><dt>${state.xp}</dt><dd>XP</dd></div><div><dt>${state.costumes.length} of ${Object.keys(COSTUMES).length}</dt><dd>Costumes</dd></div></dl></div><div class="grow"></div>${note ? `<p class="note" role="status">${note}</p>` : ''}`,
      feet: button('Send to a friend', 'share'),
    })
  },
  talk: talkScreen,
  phone: () => `<section class="screen phone"><div class="body"><div class="icons">
    ${state.apps.map(a => `<button type="button" data-act="launch:${safe(a)}"><span aria-hidden="true">${safe(a[0].toUpperCase())}</span>${safe(a)}</button>`).join('')}
    <button type="button" data-act="${state.isSetUp ? 'go:home' : 'go:door'}"><span><img src="../assets/icon.png" alt=""></span>Knock</button></div><div class="grow"></div><p style="color:#fff;text-align:center;margin-bottom:16px">This is your Home Screen. Open an app.</p></div></section>`,
  feed: () => `<section class="screen feed"><div class="nav"><b style="padding:0 10px">${safe(inside.app)}</b></div><div class="body"><p style="text-align:center;margin:54px 0 16px">A made up app. ${inside.free ? 'Hours pass in seconds here.' : 'Minutes pass in seconds here.'}</p><div class="bar"></div><div class="post"></div><div class="bar"></div><div class="post"></div></div><div class="feet">${button('Close ' + safe(inside.app), 'leave', 'soft')}</div><div class="counter" id="left"></div></section>`,
}

/// Opening an app now would break the challenge.
function held(g) {
  const w = state.week, days = w.days.length, good = w.days.filter(Boolean).length, name = state.user ? ', ' + safe(state.user) : ''
  const title = stayed ? `That was strong${name}.` : days === 0 ? 'You just promised this' : days === 6 ? 'One day before the end?' : good === days ? `${plural(days, 'good day')}, and now this?` : `You gave your word${name}`
  return page({
    center: 1, top: levels() + link('Settings', 'go:settings'),
    body: `<div class="grow"></div><div style="height:min(260px,34vh)">${me(stayed ? 'yes' : 'doubt')}</div><div class="grow"></div>${week(w.days, days)}<h1>${title}</h1><p style="margin-bottom:10px">${stayed ? `See you at ${clock(g.until)}.` : `${CHALLENGES[w.is].rule(w.goal)}. If you open ${safe(state.waiting || 'an app')} now, the whole challenge is over.`}</p>`,
    feet: stayed ? emergency() : button('I keep my word', 'stay') + link('Open it anyway', 'go:giveUp'),
  })
}
function step(title, detail, body, above = '', dark = false) {
  const i = STEPS.indexOf(place), long = clockOf(draft.night[1] - draft.night[0])
  const dots = `<div class="dots" role="img" aria-label="Step ${i + 1} of 6">${STEPS.map((_, k) => `<i class="${k <= i ? 'd' : ''} ${k === i ? 'n' : ''}"></i>`).join('')}</div>`
  const off = (place === 'apps' && !state.apps.length) || (place === 'night' && (long < 60 || long > 960))
  const saves = ['names', 'time', 'night'].includes(place)
  return page({
    dark, top: state.isSetUp ? link('Back', 'go:settings') : link('Back', 'back') + dots + '<button type="button" style="visibility:hidden">Back</button>',
    body: `${above}<h1 class="step">${title}</h1>${detail ? `<p>${detail}</p>` : ''}${body}<div style="height:12px"></div>`,
    feet: state.isSetUp ? (saves ? button('Save', 'save', dark ? 'line' : '', off) : '') : button(changing ? 'Done' : 'Next', 'next', dark ? 'line' : '', off),
  })
}

function running(g) {
  const w = Math.max(320, innerWidth), h = Math.max(480, innerHeight), p = g.pass
  return page({
    clear: `<svg viewBox="0 0 ${w} ${h}" preserveAspectRatio="xMidYMid slice" style="position:fixed;inset:0;width:100%;height:100%" aria-hidden="true">${scenery(w, h, g.left / (p.end - p.start), { ...mine(), lift: .15 })}</svg>`,
    center: 1, body: `<div class="grow"></div><h1>${plural(Math.ceil(g.left - .01), 'minute')} left</h1><p style="margin-bottom:8px">The sun sets when your pass ends.</p>`,
    feet: button('Open ' + safe(p.app), 'launch:' + safe(p.app), 'soft') + button('Finish early', 'early', 'line'),
  })
}

function talkScreen() {
  const last = talk.turns.at(-1), now = talk.pending ? null : last, finding = now?.finding
  const mood = talk.pending ? (talk.isReading ? 'reading' : 'thinking') : finding ? 'doubt' : { allow: 'yes', deny: 'no' }[now?.is] || 'listening'
  const hello = `Hi${state.user ? ' ' + state.user : ''}. What do you need from ${talk.app}?`, isNew = !talk.turns.length && !talk.pending
  const title = now ? now.reply : isNew ? hello : ''
  const old = (isNew ? '' : `<div class="old">${safe(hello)}</div>`) + talk.turns.map((t, i) => `<div class="mine">${safe(t.reason)}</div>${i < talk.turns.length - 1 || talk.pending ? `<div class="old">${safe(t.reply)}</div>` : ''}`).join('')
  const isUntrue = finding?.kind === 'untrue'
  const cards = finding ? `<div class="cards ${isUntrue ? '' : 'one'}">${isUntrue ? `<div><small>You said</small>${safe(finding.said)}</div>` : ''}<div><small>${isUntrue ? 'I saw' : 'Why I doubt it'}</small>${safe(finding.because)}</div></div>` : ''
  return page({
    top: link('Close', 'go:home') + `<button type="button" ${talk.turns.length || talk.pending ? 'disabled' : ''} data-act="other">${safe(talk.app)}${talk.turns.length || talk.pending ? '' : ' ⌄'}</button>`,
    body: `<div class="body talk" style="padding:0" id="lines"><div class="face">${me(mood, { badge: finding && (finding.kind === 'untrue' ? 'wrong' : 'unsure') })}</div>${old}
      ${talk.pending ? `<div class="mine ${talk.isReading ? 'read' : ''}">${safe(talk.pending)}</div>` : ''}${cards}
      ${talk.pending ? '<div class="typing" role="img" aria-label="Writing"><i></i><i></i><i></i></div>' : `<div class="says" role="heading" aria-level="1" aria-label="${safe(title)}">${title.split(' ').map((w, i) => `<span style="animation-delay:${i * .045}s">${safe(w)} </span>`).join('')}</div>`}</div>`,
    feet: now?.is === 'allow' ? button(`Open for ${plural(now.minutes, 'minute')}`, 'open') : (!talk.pending && Knox.offersEmergency(talk) ? emergency() : '') + `<form class="field" data-form="say"><input id="say" maxlength="280" autocomplete="off" enterkeyhint="send" placeholder="Message" aria-label="Message" ${talk.pending ? 'disabled' : ''}><button type="submit" aria-label="Send" ${talk.pending ? 'disabled' : ''}>↑</button></form>${SERVER ? `<p class="where">${hasAI() ? 'A real AI answers. What you write is sent to Cloudflare.' : 'The AI has a break. The rules of the app answer.'}</p>` : ''}`,
  })
}

// MARK: Showing them
function draw(isSame = false) {
  if (!isSame) overlay.innerHTML = ''
  const at = isSame ? $('.body')?.scrollTop : 0
  document.body.classList.toggle('still', isSame)
  app.innerHTML = screens[place]()
  $('.body').scrollTop = at
  if (place === 'talk') $('#lines').scrollTop = 1e6
  if (place === 'path') walk(isSame)
  if (place === 'path') scrolled = 0
  if (place === 'wardrobe' && !isSame) $('.body').scrollTop = scrolled
  const dark = place === 'night' || (place === 'home' && gate().is === 'bedtime')
  document.body.classList.toggle('on-dark', dark || (place === 'home' && gate().is === 'running'))
  $('meta[name=theme-color]').content = dark ? '#1F3F30' : place === 'home' && gate().is === 'running' ? PLACES[state.place].sky : '#F2ECDF'
}
/// Knox walks from the level that was seen last to the one of now, and the map follows.
function walk(isStill) {
  const to = Math.min(TRAIL.end, level()), from = isStill || calm ? to : Math.min(to, state.seen), body = $('.body'), map = $('.trail'), start = performance.now()
  const arrive = () => { const isNew = honor()?.level > state.seen; state.seen = level(); if (isNew) go('honor'); else if (less()) go('less') }
  const put = t => {
    $('#walker').setAttribute('transform', `translate(${TRAIL.x(t)} ${TRAIL.y(t) - Math.abs(Math.sin(t * Math.PI * 3)) * (t === to ? 0 : 9)})`)
    $('#walked').setAttribute('d', 'M' + Array.from({ length: Math.ceil((t - .4) * 12) + 1 }, (_, i) => { const u = Math.min(t, .4 + i / 12); return `${TRAIL.x(u)} ${TRAIL.y(u)}` }).join('L'))
    if (!isStill) body.scrollTop = TRAIL.y(t) * map.clientWidth / 360 - body.clientHeight / 2
  }
  put(from)
  if (from === to) return setTimeout(() => { if (place === 'path') arrive() }, 300)
  const long = Math.min(4, .9 * (to - from)) * 1000
  const frame = now => { if ($('.trail') !== map) return; const k = Math.min(1, Math.max(0, (now - start - 500) / long)); put(k < 1 ? from + (to - from) * (k * k * (3 - 2 * k)) : to); if (k < 1) requestAnimationFrame(frame); else { play('yes'); setTimeout(() => { if ($('.trail') === map) arrive() }, 700) } }
  requestAnimationFrame(frame)
}
function go(next) {
  advance()
  note = ''
  place = next === 'home' && state.week?.isOver && !state.week.isSeen ? 'result' : next
  draft = { user: state.user, keeper: state.keeper, free: state.free, night: [...(state.nextNight || state.night)] }
  draw()
}
function save() {
  if (place === 'names') { state.user = draft.user.trim(); state.keeper = draft.keeper.trim() || 'Knox' }
  if (place === 'time') setFree(draft.free)
  if (place === 'night') { if (state.isSetUp) state.nextNight = String(draft.night) === String(state.night) ? null : draft.night; else state.night = draft.night }
}
function dialog(title, text, buttons) {
  overlay.innerHTML = `<div class="dialog" data-act="hush"><div role="alertdialog" aria-label="${safe(title)}"><b>${safe(title)}</b>${text ? `<p>${text}</p>` : ''}${buttons}</div></div>`
  $('.big', overlay).focus()
}

// MARK: The talk
async function say(reason) {
  if (!reason.trim() || talk.pending) return
  const mine = talk
  Object.assign(talk, { pending: reason.trim(), isReading: true })
  draw(true)
  const copy = { app: talk.app, isRepeat: !!talk.isRepeat, turns: [...talk.turns] }, coming = answerTo(talk.pending, copy, known(talk.app))
  await wait(calm ? .3 : 1.4)
  if (talk !== mine || place !== 'talk') return
  talk.isReading = false; draw(true)
  const [answer] = await Promise.all([coming, wait(calm ? .2 : .9)])
  if (talk !== mine || place !== 'talk') return
  Object.assign(talk, { turns: copy.turns, isRepeat: copy.isRepeat })
  talk.pending = null
  draw(true)
  play(answer.finding ? 'doubt' : { allow: 'yes', deny: 'no' }[answer.is] || 'knock')
  if (answer.is !== 'allow' && !isPlaying) $('#say').focus()
}

function start(name, minutes, isEmergency) {
  if (isEmergency) state.emergency = true
  state.passes.push({ app: name, start: state.now, end: state.now + minutes, emergency: isEmergency, reasons: isEmergency ? [] : talk.turns.map(t => t.reason) })
}

/// The key slides in and turns, and the keyhole grows until the way is open.
async function open() {
  const minutes = talk.turns.at(-1).minutes, name = talk.app
  const w = innerWidth, h = innerHeight, s = Math.min(w * .62, 260) / 240, x = w / 2 - 120 * s, y = h * .4 - 140 * s
  app.innerHTML = `<div class="opening"><svg viewBox="0 0 ${w} ${h}"><defs><clipPath id="way"><path id="hole2" d="${KEYHOLE}"/></clipPath></defs>
    <g id="keeper" transform="translate(${x} ${y}) scale(${s})"></g>
    <g id="land" clip-path="url(#way)" opacity="0">${scenery(w, h, 1, { ...mine(), lift: .15 })}</g><g id="key" opacity="0">${KEY}</g></svg></div>`
  const look = mood => { const svg = $('svg', new DOMParser().parseFromString(me(mood, { lock: 1 }), 'text/html')); $('.shadow', svg).remove(); $('#keeper').innerHTML = svg.innerHTML }
  look('listening')
  const zoom = z => $('#hole2').setAttribute('transform', `translate(${x + 120 * s} ${y + 102 * s}) scale(${s * z}) translate(-120 -102)`)
  zoom(1)
  const key = (dx, dy, r, turn = 1) => $('#key').setAttribute('transform', `translate(${w / 2 + dx} ${y + 200 * s + dy}) rotate(${r}) scale(${s} ${s * turn}) translate(-60 0)`)
  const ease = t => 1 - (1 - t) ** 3
  const run = (seconds, change) => new Promise(done => {
    const from = performance.now(), limit = calm ? .01 : seconds
    const frame = now => { const t = Math.min(1, Math.max(0, (now - from) / limit / 1000)); if (!$('#key')) return done(); change(t); t < 1 ? requestAnimationFrame(frame) : done() }
    requestAnimationFrame(frame)
  })
  await run(.9, t => { const e = 1 - ease(t); key(-(w / 2 + 60) * e, 130 * e - 26 * Math.sin(t * Math.PI), -32 * e); $('#key').setAttribute('opacity', Math.min(1, t * 4)) })
  play('key')
  await run(.4, t => key(0, 0, 0, Math.cos(t * Math.PI)))
  if (!$('#key')) return
  look('yes')
  await wait(calm ? 0 : .25)
  play('open')
  await run(.35, t => { $('#land').setAttribute('opacity', t); $('#key').setAttribute('opacity', 1 - t) })
  await run(.9, t => zoom(1 + 16 * t * t))
  if (!$('.opening')) return
  start(name, minutes, false)
  place = 'home'; draw(true)
}

// MARK: Inside a gated app, where time runs fast
let timer
function launch(name) {
  const g = gate()
  state.opened = true
  if (g.is !== 'free' && g.is !== 'running') {
    // This is what the automation does on the iPhone.
    talk = null; stayed = false; state.waiting = name; go('home'); play('knock')
    return
  }
  const use = state.visits[name] ||= { count: 0, minutes: 0 }
  use.count++
  if (state.isSetUp) Object.assign(state, { late: Math.min(state.late, until(state.night[0]) - state.now), early: Math.min(state.early, sinceMorning()) })
  inside = { app: name, free: g.is === 'free', left: g.is === 'free' && state.isSetUp ? Math.min(g.left, until(state.night[0]) - state.now) : g.left }
  place = 'feed'; draw()
  clearInterval(timer)
  timer = setInterval(() => {
    // The end is slower, so the notice can be read.
    const speed = !inside.free ? .5 : state.isSetUp && inside.left > 6 ? 12 : 1, step = Math.min(speed / 4, inside.left)
    if (state.isSetUp) { state.now += step; use.minutes += step; if (inside.free) state.used += step }
    const before = inside.left, notice = inside.free ? 5 : 1
    inside.left -= step
    count()
    if (state.isSetUp && before > notice && inside.left <= notice && inside.left > 0) tell(notice)
    if (inside.left <= 1e-6) { clearInterval(timer); alarm() }
  }, 250)
  count()
}
function count() { if ($('#left')) $('#left').textContent = inside.free ? hours(Math.ceil(inside.left)) + ' of free time left' : `${Math.floor(inside.left + 1e-6)}:${String(Math.floor(inside.left * 60 % 60)).padStart(2, '0')} left` }
/// The notice that comes a while before the end.
function tell(minutes) {
  play('knock')
  overlay.innerHTML = `<div class="notice" role="status"><img src="../assets/icon.png" alt=""><div><b>${plural(minutes, 'minute')} left</b>${minutes === 5 ? 'Then your free time in' : 'Then your pass for'} ${safe(inside.app)} ${minutes === 5 ? 'is used up.' : 'ends.'}</div></div>`
  const mine = $('.notice')
  setTimeout(() => mine.remove(), 4500)
}
function alarm() {
  // Knock comes to the front by itself, and the alarm is there in case it can't.
  if (current !== 'alarm' && state.isSetUp) {
    const mine = inside
    play('doubt')
    overlay.innerHTML = '<div class="notice" role="status"><img src="../assets/icon.png" alt=""><div><b>Your time is up</b>Knock comes to the front.</div></div>'
    return setTimeout(() => { if (inside === mine) { leave(); play('knock'); go('home') } }, 1600)
  }
  play('doubt'); setTimeout(() => play('knock'), 500)
  overlay.innerHTML = `<div class="alarm" role="alertdialog" aria-label="Your time is up">${BELL.replace('#FFFDF8', 'none').replaceAll('#2F5D46', '#F2ECDF')}<h1>Your time is up</h1>${button('Leave', 'left', 'soft')}</div>`
  $('.big', overlay).focus()
}
function leave() { clearInterval(timer); state.closed = true; inside = null; overlay.innerHTML = '' }

// MARK: Jumping to a situation. The scenes that use it are in scenes.js.
function jump(to) {
  clearInterval(timer); inside = null; overlay.innerHTML = ''; talk = null
  const s = state, move = minute => { s.now += clockOf(minute - clockOf(s.now)) || 0; advance() }
  if (to === 'setup') { Object.assign(s, { isSetUp: false, opened: false, closed: false, nextFree: null, nextNight: null, passes: [] }); changing = false; return go('welcome') }
  if (!s.isSetUp) { s.isSetUp = true; s.opened = s.closed = true; s.day = dayOf(s.now) }
  // A pass that still runs would hide what was asked for.
  const end = () => { const p = s.passes.at(-1); if (p && p.end > s.now) p.end = s.now }
  end()
  const noon = s.night[1] + 330
  if (to === 'next' || to === 'free' || to === 'used') { if (to === 'next' || isNight() || s.used > 0 || s.passes.length) { s.now = until(s.night[1]); advance() } }
  if (to === 'free' || to === 'used') move(noon)
  if (to === 'used') { s.used = s.free; s.visits = { [s.apps[0] || 'Instagram']: { count: 4, minutes: 52 } } }
  if (to === 'night') s.now = isNight() ? s.now : until(s.night[0])
  if (+to) { s.xp = (to - 1) * 100; s.seen = to - 1; s.asked = to - 1; Object.assign(s, { coins: 0, spent: 0, costumes: [], costume: '' }); if (PLACES[s.place].level > to) s.place = 'hills'; return go('path') }
  if (to === 'held') {
    s.nextWeek = null; s.week = null; Object.assign(s, { emergency: false, passes: [], visits: {}, used: 0, late: Infinity, early: Infinity })
    startWeek('evenings', true)
    while (s.week.waits || s.week.days.length < 3) { s.now = until(s.night[1]); advance() }
    s.now = until(s.night[0]) - 90; stayed = false; return go('phone')
  }
  if (to === 'week') { s.week = null; Object.assign(s, { emergency: false, passes: [], visits: {}, late: Infinity }); s.nextWeek = null; startWeek('fewer'); while (!s.week.isOver) { s.now = until(s.night[1]); advance() } }
  go('home')
}

// MARK: Taps
let raps = 0, pause
const acts = {
  start() { play('knock'); go('names') },
  back() { changing ? (changing = false, go('done')) : go(STEPS[STEPS.indexOf(place) - 1] || 'welcome') },
  next() { save(); const last = changing; changing = false; go(last ? 'done' : STEPS[STEPS.indexOf(place) + 1] || 'done') },
  save() { save(); go('settings') },
  change(to) { changing = true; go(to) },
  edit: to => go(to),
  go(to) { talk = null; raps = 0; clearTimeout(pause); go(to) },
  finish() { play('key'); Object.assign(state, { isSetUp: true, loweredFrom: null, raisedOn: null, nextFree: null, nextNight: null, used: 0, visits: {}, passes: [], emergency: false, late: Infinity, early: Infinity, day: dayOf(state.now) }); go('home') },
  keeper(name) { draft.keeper = name; draw(true) },
  drop(name) { state.apps = state.apps.filter(a => a !== name); draw(true) },
  add(name) { state.apps.push(name); draw(true) },
  turn(step) { draft.free += Number(step); draw(true) },
  sounds() { state.sounds = !state.sounds; draw(true); play('knock') },
  async share() {
    const text = `${honor() ? honor().name + ', level' : 'Level'} ${level()}, ${state.xp} XP in Knock. ${state.costume ? `${safe(state.keeper)} wears the ${RANKS[COSTUMES[state.costume].rank].name.toLowerCase()} ${COSTUMES[state.costume].name}. ` : ''}Which level are you?`
    try { navigator.share ? await navigator.share({ text }) : await navigator.clipboard.writeText(text); note = navigator.share ? '' : 'Copied. Send it to a friend.' } catch { note = '' }
    if (place === 'card') draw(true)
  },
  gaveUp() { const app = state.waiting; giveUp(); state.waiting = null; if (app && gate().is === 'free') launch(app); else go('home') },
  try(id) { shown = id; scrolled = $('.body').scrollTop; go('costume') },
  buy(id) { buy(id); play('key'); note = 'new'; draw(true); note = '' },
  pick(i) { picked = +i; draw(true) },
  stay() { stayed = true; play('yes'); go('home') },
  breathe() { let left = 10; const tick = () => { const n = $('#breath'); if (!n) return; n.textContent = left || ''; $('[data-act=gaveUp]').disabled = left > 0; if (left-- > 0) pause10 = setTimeout(tick, 1000) }; clearTimeout(pause10); place = 'breathe'; draw(); tick() },
  less(is) { answerLess(is === 'yes'); if (is === 'yes') play('key'); go('path') },
  begin() { const { id, hard } = offers()[picked]; startWeek(id, hard); play('yes'); go('challenge') },
  seen(to) { state.week.isSeen = true; go(to) },
  wear(what) {
    const [kind, id] = what.split(':'), far = kind === 'place' && PLACES[id].level > level()
    note = far ? `${PLACES[id].name} comes with level ${PLACES[id].level}.` : ''
    if (!far) { state[kind] = id; play('rap') }
    draw(true)
  },
  // In the app, the iPhone feels real knocks. A page is not told about them.
  rap() {
    clearTimeout(pause); raps++; play('rap')
    document.querySelectorAll('.raps i').forEach((dot, i) => dot.classList.toggle('on', i < raps))
    $('.rap').animate?.([{ transform: 'none' }, { transform: 'scale(.92)' }, { transform: 'scale(1.05)' }, { transform: 'none' }], 300)
    pause = setTimeout(() => {
      const isDone = raps >= 3
      raps = 0
      if (place !== 'home' || gate().is !== 'open') return
      isDone ? acts.knock(true) : document.querySelectorAll('.raps i').forEach(dot => dot.classList.remove('on'))
    }, raps >= 3 ? 300 : 1500)
  },
  knock(isKnocked) { if (!state.apps.length) return go('apps'); talk = { app: state.waiting && state.apps.includes(state.waiting) ? state.waiting : state.apps[0], turns: [] }; place = 'talk'; draw(); if (isKnocked !== true) play('knock'); $('#say').focus() },
  other() { talk.app = state.apps[(state.apps.indexOf(talk.app) + 1) % state.apps.length]; draw(true) },
  open,
  early() { state.passes.at(-1).end = state.now; go('home') },
  emergency() { dialog('Use your emergency pass?', '5 minutes, once a day.' + (state.week && !state.week.isOver && !state.week.waits ? ' Today earns nothing then.' : ''), state.apps.map(a => button('Open ' + safe(a), 'urgent:' + safe(a), 'soft')).join('') + button('Cancel', 'hush')) },
  urgent(name) { start(name, 5, true); launch(name) },
  hush() { overlay.innerHTML = '' },
  phone() { if (inside) leave(); talk = null; place = 'phone'; draw() },
  launch,
  leave() { leave(); state.isSetUp ? (place = 'phone', draw()) : go('door') },
  left() { leave(); state.isSetUp ? go('home') : go('door') },
  hide() { sheet.hidden = true; $('#demo').focus() },
  scene: show,
  every: list,
}
addEventListener('click', event => {
  if (event.isTrusted !== false && !event.target.closest('#guide, #sheet, #demo')) isPlaying = 0
  const target = event.target.closest('[data-act]')
  if (!target) { if (!sheet.hidden && !sheet.contains(event.target) && !event.target.closest('#demo, #guide')) sheet.hidden = true; return }
  // The dark area around a dialog closes it, but the dialog itself does not.
  if (target.classList.contains('dialog') && event.target !== target) return
  const [name, ...rest] = target.dataset.act.split(':')
  if (sheet.contains(target)) sheet.hidden = true
  acts[name](rest.join(':'))
})
$('#demo').onclick = () => sheet.hidden ? list() : sheet.hidden = true
addEventListener('keydown', event => { if (event.key === 'Escape') { sheet.hidden = true; if (!inside) overlay.innerHTML = '' } })
addEventListener('input', event => {
  isPlaying = 0
  const { id, value } = event.target
  if (id === 'user') draft.user = value
  if (id === 'keeper') { draft.keeper = value || 'Knox'; for (const c of document.querySelectorAll('.chip.on')) c.classList.remove('on') }
})
addEventListener('change', event => {
  const { id, value } = event.target
  if ((id === 'from' || id === 'to') && value) { const [h, m] = value.split(':').map(Number); draft.night[id === 'from' ? 0 : 1] = h * 60 + m; draw(true) }
})
addEventListener('submit', event => {
  event.preventDefault()
  if (event.target.dataset.form === 'say') return say($('#say').value)
  const name = $('#other').value.trim()
  if (name && !state.apps.some(a => a.toLowerCase() === name.toLowerCase())) state.apps.push(APPS.find(a => a.toLowerCase() === name.toLowerCase()) || name)
  draw(true)
})
// Outside of the fast apps, a pass and the free time run in real time.
let seen = Date.now()
setInterval(() => {
  const passed = (Date.now() - seen) / 60000
  seen = Date.now()
  if (inside) return
  const before = gate().is
  state.now += passed
  if (place === 'home' && !overlay.innerHTML && sheet.hidden && (before !== gate().is || before === 'running')) { advance(); draw(true) }
}, 1000)

const wanted = new URLSearchParams(location.search).get('start')
if (wanted) state.user = 'Sam'
if (!wanted) go('welcome')
// The small phone on the front page has no room for the guide.
else if (document.body.classList.contains('framed') || !SCENES.some(s => s.id === wanted)) jump(wanted)
else show(wanted)
