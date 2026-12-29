'use strict'
// Draws the moving pictures of the README from the same shapes as the demo.
// Run: node docs/art/svg.js (needs fonttools for the small copy of the font)
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process')
const root = path.join(__dirname, '../..')
const { knox, scenery, picture, VISITORS, KEYHOLE, KEY } = new Function(fs.readFileSync(path.join(root, 'site/demo/drawings.js'), 'utf8') + ';return { knox, scenery, picture, VISITORS, KEYHOLE, KEY }')()

function font(name, text) {
  const out = path.join(require('os').tmpdir(), name + '.woff2')
  execFileSync('python3', ['-m', 'fontTools.subset', path.join(root, `App/Fonts/Outfit-${name}.ttf`), `--text=${text}`, `--output-file=${out}`, '--layout-features=*'])
  return fs.readFileSync(out).toString('base64')
}
const face = (weight, name, text) => `@font-face{font-family:O;font-weight:${weight};src:url(data:font/ttf;base64,${font(name, text)})}`
// Pictures in a README get no style sheet, so the moves of the demo go in.
const moves = fs.readFileSync(path.join(root, 'site/demo/demo.css'), 'utf8').split('/* Knox */')[1].split('/* The talk */')[0].replace(/\.knox \{[^}]*\}/, '')
const calm = '@media(prefers-reduced-motion:reduce){*{animation:none!important}}'
const inner = svg => svg.replace(/^<svg[^>]*>/, '').replace(/<\/svg>$/, '')
const save = (name, svg) => fs.writeFileSync(path.join(__dirname, name), svg.replace(/\s*\n\s*/g, ''))

// MARK: The header
const words = ['Knock', 'Your apps have a door now.', 'Free time first. Then Knox asks what for.']
const W = 1280, H = 600
save('hero.svg', `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W} ${H}" role="img" aria-label="Knock. Your apps have a door now."><style>
  ${face(600, 'SemiBold', words[0] + words[1])}${face(400, 'Regular', words[2])}${moves}${calm}
  text{font-family:O,sans-serif;fill:#1F2A22}
  .sunup{animation:sunup 10s ease-in-out infinite}@keyframes sunup{0%,100%{transform:translateY(46px)}50%{transform:none}}
  .cloud{animation:drift 60s linear infinite}@keyframes drift{from{transform:translateX(-300px)}to{transform:translateX(1500px)}}
  .far{animation:slow 14s ease-in-out infinite}@keyframes slow{50%{transform:translateX(-26px)}}
  .slide{animation:slide 10s cubic-bezier(.3,.7,.3,1) infinite}
  @keyframes slide{0%,18%{transform:translate(-560px,150px) rotate(-34deg);opacity:0}22%{opacity:1}36%,74%{transform:none;opacity:1}86%,100%{transform:translate(-200px,60px) rotate(-18deg);opacity:0}}
  .turn{animation:turn 10s ease-in-out infinite}@keyframes turn{0%,42%{transform:none}48%,66%{transform:scaleY(-1)}72%,100%{transform:none}}
  .plain{animation:plain 10s step-end infinite}@keyframes plain{0%{opacity:1}47%{opacity:0}72%{opacity:1}}
  .happy{opacity:0;animation:happy 10s step-end infinite}@keyframes happy{0%{opacity:0}47%{opacity:1}72%{opacity:0}}
  .jump{animation:jump 10s ease-in-out infinite;transform-origin:120px 246px}@keyframes jump{0%,48%{transform:none}51%{transform:translateY(-26px)}54%{transform:none}57%{transform:translateY(-14px)}60%,100%{transform:none}}
  </style><defs><clipPath id="r"><rect width="${W}" height="${H}" rx="36"/></clipPath></defs><g clip-path="url(#r)">
  <rect width="${W}" height="${H}" fill="#FBE9C6"/><circle class="sunup" cx="690" cy="170" r="74" fill="#F2C879"/>
  <g class="cloud" fill="#FFFDF8" opacity=".75"><rect y="96" width="150" height="34" rx="17"/><rect x="38" y="74" width="78" height="40" rx="20"/></g>
  <g class="far"><path d="M-60 440Q260 330 620 410T1360 350V600H-60z" fill="#9DB98E"/><g transform="translate(560 70) scale(.9)">${picture(VISITORS[0].art)}</g></g>
  <path d="M0 520Q380 420 760 500T1280 480V600H0z" fill="#5F8A63"/>
  <text x="84" y="236" font-size="138" font-weight="600" letter-spacing="-3">${words[0]}</text>
  <text x="90" y="306" font-size="42" font-weight="600">${words[1]}</text><text x="90" y="354" font-size="26" fill="#46513F">${words[2]}</text>
  <g transform="translate(830 66) scale(1.68)"><g class="jump"><g class="plain">${inner(knox('listening', { lock: 1 }))}</g><g class="happy">${inner(knox('yes', { lock: 1 }))}</g>
  <g transform="translate(64 200)"><g class="slide"><g class="turn">${KEY.replace(/ry?="NaN"/g, '')}</g></g></g></g></g></g></svg>`)

// MARK: The moods
const moods = [['listening', 'Listens'], ['reading', 'Reads'], ['thinking', 'Thinks'], ['yes', 'Yes'], ['no', 'Not now'], ['doubt', 'Doubts'], ['asleep', 'Sleeps']]
// They start their moves again and again, so nobody misses them.
const again = '.no .sway,.doubt .sway{animation:shake2 4s ease infinite!important}@keyframes shake2{0%,80%,100%{transform:none}83%{transform:translateX(-11px)}87%{transform:translateX(10px)}91%{transform:translateX(-7px)}95%{transform:translateX(4px)}}.yes .sway{animation:hop2 3s ease infinite!important}@keyframes hop2{0%,78%,100%{transform:none}88%{transform:translateY(-24px)}}'
save('moods.svg', `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1280 300" role="img" aria-label="Knox listens, reads, thinks, says yes, says not now, doubts and sleeps"><style>${face(600, 'SemiBold', moods.map(m => m[1]).join('') + '✕?z')}${moves}${again}${calm}text{font-family:O,sans-serif}</style>
  <rect width="1280" height="300" rx="36" fill="#F2ECDF"/>${moods.map(([mood, label], i) => `<g transform="translate(${40 + i * 174} 34) scale(.65)"><g class="knox ${mood}">${inner(knox(mood, { badge: mood === 'doubt' && 'unsure' }))}</g></g><text x="${118 + i * 174}" y="258" text-anchor="middle" font-size="24" font-weight="600" fill="#1F2A22">${label}</text>`).join('')}</svg>`)

// MARK: Buttons
for (const [name, label, back, ink, width] of [['try', 'Try it in your browser', '#2F5D46', '#FFFFFF', 300], ['install', 'Put it on your iPhone', '#F2C879', '#1F2A22', 290]]) {
  save(`button-${name}.svg`, `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="60" viewBox="0 0 ${width} 60" role="img" aria-label="${label}"><style>${face(600, 'SemiBold', label)}</style><rect width="${width}" height="60" rx="30" fill="${back}"/><text x="${width / 2}" y="37" text-anchor="middle" font-family="O,sans-serif" font-size="21" font-weight="600" fill="${ink}">${label}</text></svg>`)
}
