// The demo has to answer like the app. See Core/Tests/CoachCoreTests/WebTalkTests.swift.
const Knox = require('./demo/knox.js')
const { scenes, talks } = require(process.argv[2] || './talks.json')
let wrong = 0, count = 0
for (const { scene, lines, answers } of talks) {
  const talk = { app: 'Instagram', turns: [] }, me = { ...scenes[scene], clock: 'TIME' }
  const said = []
  for (const line of lines) {
    if (talk.turns.at(-1)?.is === 'allow') break
    const t = Knox.add(line, talk, me), f = t.finding
    said.push(`${t.is}${t.is === 'allow' ? ' ' + t.minutes : ''}: ${t.reply}${f ? ` [${f.kind}: ${f.kind === 'untrue' ? f.said + ', ' : ''}${f.because}]` : ''}${Knox.offersEmergency(talk) ? ' +' : ''}`)
    count++
  }
  if (JSON.stringify(said) !== JSON.stringify(answers)) {
    wrong++
    const i = said.findIndex((s, i) => s !== answers[i])
    if (wrong <= 25) console.log(`${scene}: ${JSON.stringify(lines.slice(0, i + 1))}\n  app:  ${answers[i]}\n  page: ${said[i]}`)
  }
}
console.log(`${count} answers in ${talks.length} talks, ${wrong} talks differ`)
if (wrong || !count) process.exit(1)
