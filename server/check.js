// The server has to treat a model like the app does. See WebTalkTests.swift.
const Knox = require('../site/demo/knox.js'), Voice = require('./voice.js')
const { scenes } = require('../site/talks.json'), { talks, date, clock } = require(process.argv[2] || './talks.json')
let wrong = 0, count = 0
for (const { scene, steps, isFull } of talks) {
  const talk = { app: 'Instagram', turns: [] }, me = { ...scenes[scene], date, clock }
  // 30 minutes ago, in 4 minutes. The other file holds no times.
  me.checkIns = me.checkIns.map(c => ({ ...c, time: clock.replace('10', '36').replace('6:', '5:').replace('18:', '17:').replace('11:', '10:').replace('23:', '22:'), minutes: 4 }))
  for (const step of steps) {
    if (talk.turns.at(-1)?.is === 'allow') break
    const asked = Voice.briefing(talk, step.text, me)
    const turn = Knox.add(step.text, talk, me, Voice.check(step.model, step.text, talk, me)), told = Voice.speaking(talk, me)
    const fits = told ? step.tries.findIndex(words => Voice.say(talk, words, told.instructions)) : -1, f = turn.finding
    const result = `${turn.isTalk ? 'talk' : turn.is}${turn.is === 'allow' ? ' ' + turn.minutes : ''} ${fits}: ${turn.reply}${f ? ` [${f.kind}: ${f.because}]` : ''}`
    count++
    const pairs = [[step.result, result], ...isFull ? [[step.asked, asked], [step.told, told?.instructions]] : []]
    const bad = pairs.find(([a, b]) => a !== b)
    if (!bad) continue
    if (++wrong <= 25) {
      const [a = '', b = ''] = bad, i = Math.max(0, [...a].findIndex((c, i) => c !== b[i]) - 40)
      console.log(`${scene} ${JSON.stringify(steps.slice(0, steps.indexOf(step) + 1).map(s => s.text))} ${JSON.stringify(step.model)} ${JSON.stringify(step.tries)}\n  app:    ${a.slice(i, i + 300)}\n  server: ${b.slice(i, i + 300)}`)
    }
    break
  }
}
console.log(`${count} answers of a model in ${talks.length} talks, ${wrong} differ`)
if (wrong || !count) process.exit(1)
