// Writes the links to all scenes of the demo into the front page.
const fs = require('fs'), page = process.argv[2]
const SCENES = new Function(fs.readFileSync(__dirname + '/demo/scenes.js', 'utf8').split('const REAL')[0] + '; return SCENES')()
const groups = []
for (const s of SCENES) s.group ? groups.push({ name: s.group, scenes: [] }) : groups.at(-1).scenes.push(s)
const html = groups.map(g => `<h3>${g.name}</h3>\n    <ul>${g.scenes.map(s => `<li><a href="demo/?start=${s.id}">${s.name}</a></li>`).join('')}</ul>`).join('\n    ')
const text = fs.readFileSync(page, 'utf8')
if (!text.includes('<!-- SCENES -->')) throw Error('The front page has no place for the scenes')
fs.writeFileSync(page, text.replace('<!-- SCENES -->', html))
