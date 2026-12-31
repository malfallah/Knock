'use strict'
// Where the AI of this demo lives, see the folder server. Without an address, or when it does
// not answer, Knox uses the rules of the app in this page.
const SERVER = new URLSearchParams(location.search).has('rules') ? '' : { 'malfallah.github.io': 'https://knock.becauzeiamamerica.workers.dev/', localhost: window.TEST_SERVER }[location.hostname] || ''
/// Set after a failure, so nobody waits again and again.
let restsUntil = 0
const hasAI = () => !!SERVER && Date.now() > restsUntil

/// The next answer: from the AI if it is there, else from the rules.
async function answerTo(reason, talk, me) {
  if (!hasAI()) return Knox.add(reason, talk, me)
  const stop = new AbortController(), limit = setTimeout(() => stop.abort(), 15000)
  try {
    const response = await fetch(SERVER, { method: 'POST', signal: stop.signal, headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ reason, talk, me }) })
    if (!response.ok) throw response.status
    const { turn, isRepeat } = await response.json()
    if (!['ask', 'deny', 'allow'].includes(turn?.is) || !turn.reply) throw 'odd answer'
    talk.isRepeat = isRepeat
    talk.turns.push(turn)
    return turn
  } catch (problem) {
    // Too many messages: a minute. The free use of the day is over, or no way there: longer.
    restsUntil = Date.now() + (problem === 429 ? 60000 : 600000)
    return Knox.add(reason, talk, me)
  } finally { clearTimeout(limit) }
}
