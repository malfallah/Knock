// The AI behind the demo on the website. It does what the app does on the iPhone: a model
// reads the reason, the rules check it and decide, and the model says it in its own words.
// It keeps nothing: every request brings the talk, and gets the next answer.
import Knox from '../site/demo/knox.js'
import Voice from './voice.js'

const PAGES = ['https://malfallah.github.io']
/// The first one that answers is taken. Models come and go.
const MODELS = ['@cf/google/gemma-4-26b-a4b-it', '@cf/zai-org/glm-4.7-flash', '@cf/meta/llama-3.2-3b-instruct']
const SHAPE = `

Answer only with JSON, like {"decision":"ask","minutes":0,"doubt":"","reply":"..."}. decision: talk, ask, deny or allow. minutes: 0 to 10, and 0 unless you allow. doubt: why this must be a lie, in one short sentence, empty if it could be true. reply: one or two short sentences.`

let working = 0
async function ask(env, messages, temperature, longest) {
  let problem
  for (let i = working; i < MODELS.length; i++) {
    try {
      const result = await within(9, env.AI.run(MODELS[i], { messages, temperature, top_p: .9, max_tokens: longest, chat_template_kwargs: { enable_thinking: false } }))
      const text = result?.choices?.[0]?.message?.content ?? result?.response
      const words = (typeof text === 'object' && text ? JSON.stringify(text) : String(text ?? '')).replace(/<think>[^]*?<\/think>/g, '').trim()
      if (!words) throw Error('no words')
      working = i
      return words
    } catch (error) {
      problem = error
      console.log(MODELS[i], String(error))
      // The free use of today is over, for all models. So is waiting for a slow one.
      if (/neurons|4006|3036|too slow/i.test(String(error))) break
    }
  }
  throw problem
}
const within = (seconds, work) => Promise.race([work, new Promise((_, no) => setTimeout(() => no(Error('too slow')), seconds * 1000))])

function verdict(text) {
  const v = JSON.parse(text.slice(text.indexOf('{'), text.lastIndexOf('}') + 1))
  if (!['talk', 'ask', 'deny', 'allow'].includes(v.decision)) throw Error('no decision')
  return { is: v.decision, minutes: Math.min(10, Math.max(0, Math.round(+v.minutes) || 0)), reply: String(v.reply || ''), doubt: String(v.doubt || '') }
}

/// The next answer of Knox. Throws when the model can't answer at all.
export async function next(env, talk, reason, me) {
  let answer
  if (!Knox.chat(reason, talk, me)) {
    const said = await ask(env, [{ role: 'system', content: Voice.JUDGING + SHAPE }, { role: 'user', content: Voice.briefing(talk, reason, me) }], 0, 160)
    try { answer = Voice.check(verdict(said), Knox.cut(reason), talk, me) } catch (error) { console.log('No verdict', String(error)) }
  }
  const turn = answer ? Knox.add(reason, talk, me, answer) : Knox.add(reason, talk, me), prompt = Voice.speaking(talk, me)
  if (!prompt) return turn
  const messages = [{ role: 'system', content: prompt.instructions }, ...prompt.history.flatMap(t => [{ role: 'user', content: t.reason }, { role: 'assistant', content: t.reply }]), { role: 'user', content: prompt.message }]
  try {
    for (const warmth of [.4, .8]) if (Voice.say(talk, await ask(env, messages, warmth, 90), prompt.instructions)) { turn.isOwn = true; break }
  } catch (error) { console.log('The plain words stay', String(error)) }
  return turn
}

// MARK: What comes in is only taken in its right shape
const text = (value, longest) => { if (typeof value !== 'string' || value.length > longest) throw Error('bad text'); return value }
const whole = (value, most) => { if (!Number.isFinite(value) || value < 0 || value > most) throw Error('bad number'); return value }
const list = (value, most, each) => { if (!Array.isArray(value) || value.length > most) throw Error('bad list'); return value.map(each) }
function clean({ reason, talk, me }) {
  return {
    reason: text(reason, 600),
    talk: {
      app: text(talk.app, 40), isRepeat: !!talk.isRepeat,
      turns: list(talk.turns, 40, t => ({
        reason: text(t.reason, 600), reply: text(t.reply, 600), is: ['ask', 'deny'].includes(t.is) ? t.is : 'ask', isTalk: !!t.isTalk,
        finding: t.finding ? { kind: t.finding.kind === 'untrue' ? 'untrue' : 'doubtful', said: text(t.finding.said, 600), because: text(t.finding.because, 300) } : null,
      })),
    },
    me: {
      user: text(me.user, 15), keeper: text(me.keeper, 15), apps: list(me.apps, 30, a => text(a, 40)), clock: text(me.clock, 12), date: text(me.date, 40),
      passesLeft: whole(me.passesLeft, 3), hasEmergencyPass: !!me.hasEmergencyPass, most: whole(me.most, 10), use: { visits: whole(me.use.visits, 1e4), seconds: whole(me.use.seconds, 1e5) },
      checkIns: list(me.checkIns, 9, c => ({ reasons: list(c.reasons, 40, r => text(r, 600)), time: text(c.time, 12), app: text(c.app, 40), minutes: whole(c.minutes, 10), isUsed: true })),
    },
  }
}

export default {
  async fetch(request, env) {
    const page = request.headers.get('Origin') || '', isOurs = PAGES.includes(page)
    const headers = { 'Access-Control-Allow-Origin': isOurs ? page : PAGES[0], 'Access-Control-Allow-Headers': 'Content-Type', 'Access-Control-Max-Age': '86400', Vary: 'Origin', 'Cache-Control': 'no-store' }
    const answer = (status, body) => Response.json(body, { status, headers })
    if (request.method === 'OPTIONS') return new Response(null, { headers })
    if (request.method !== 'POST') return answer(200, { knock: 'The AI of the demo is here. Try it: https://malfallah.github.io/Knock/demo/' })
    if (!isOurs) return answer(403, { error: 'Only for the demo' })
    // A visitor who writes faster than this gets the rules.
    if (env.VISITS && !(await env.VISITS.limit({ key: request.headers.get('CF-Connecting-IP') || 'unknown' })).success) return answer(429, { error: 'Too fast' })
    let input
    try {
      const body = await request.text()
      if (body.length > 40000) throw Error('too long')
      input = clean(JSON.parse(body))
    } catch { return answer(400, { error: 'Not understood' }) }
    try {
      const turn = await next(env, input.talk, input.reason, input.me)
      return answer(200, { turn, isRepeat: !!input.talk.isRepeat })
    } catch (error) { return answer(503, { error: 'The AI has a break' }) }
  },
}
