'use strict'
// The same shapes as in the app.
const KEYHOLE = 'M120 22a80 80 0 0 1 46 145l26 66q4 13-10 13H58q-14 0-10-13l26-66A80 80 0 0 1 120 22z'
const FOREST = '#2F5D46', INK = '#1F2A22', FIELD = '#FFFDF8', SAND = '#F2ECDF'

function knox(mood = 'listening', { badge, lock, tint = FOREST, eye = FIELD, pupil = INK } = {}) {
  let eyes = '', lids = ''
  for (const side of [-1, 1]) {
    const x = 120 + side * 29
    if (mood === 'yes' || mood === 'asleep') {
      const up = mood === 'yes'
      eyes += `<path d="M${x - 20} ${up ? 102 : 96}q20 ${up ? -30 : 16} 40 0" fill="none" stroke="${eye}" stroke-width="6.5" stroke-linecap="round"/>`
      continue
    }
    const [dx, dy] = { thinking: [6, -7], reading: [0, 8], no: [0, 3], doubt: [0, 3] }[mood] || [0, 0]
    eyes += `<circle cx="${x}" cy="96" r="20" fill="${eye}"/><g class="pupils"><circle cx="${x + dx}" cy="${96 + dy}" r="10" fill="${pupil}"/><circle cx="${x + dx + 3.5}" cy="${93 + dy}" r="3" fill="#fff"/></g>`
    if (mood === 'no' || (mood === 'doubt' && side < 0)) {
      lids += `<path d="M${x - 23} 72h46v${side < 0 ? 22 : 14}l-46 ${side < 0 ? -8 : 8}z" fill="${tint}"/>`
    } else if (mood === 'doubt') {
      lids += `<path d="M130 66q19-13 38-1" fill="none" stroke="${eye}" stroke-width="6" stroke-linecap="round"/>`
    }
  }
  const mouth = {
    listening: 'M107 134q13 9 26 0', reading: 'M111 137h18', thinking: 'M111 137h18', yes: 'M101 130q19 25 38 0',
    no: 'M105 141q15-12 30 0', doubt: 'M108 139q14-7 26-2', asleep: 'M114 136q6 6 12 0',
  }[mood]
  const mark = badge
    ? `<g class="badge"><circle cx="184" cy="44" r="24" fill="${badge === 'wrong' ? '#C2603A' : '#F2C879'}"/><text x="184" y="54" text-anchor="middle" font-size="28" font-weight="600" fill="${badge === 'wrong' ? '#fff' : INK}">${badge === 'wrong' ? '✕' : '?'}</text></g>`
    : ''
  const sleep = mood === 'asleep' ? `<g fill="${tint === FOREST ? '#9DB98E' : SAND}" font-weight="600"><text x="204" y="58" font-size="34">z</text><text x="226" y="32" font-size="24">z</text></g>` : ''
  return `<svg class="knox ${mood}" viewBox="0 0 240 280" role="img" aria-label="Knox, ${mood}">
    <ellipse class="shadow" cx="120" cy="268" rx="54" ry="6.5" fill="${INK}" opacity=".13"/>
    <g class="all"><g class="sway"><path d="${KEYHOLE}" fill="${tint}"/>
    <path d="M122 38a64 64 0 0 1 34 117" fill="none" stroke="#fff" stroke-opacity=".16" stroke-width="5" stroke-linecap="round"/>
    <g class="eyes">${eyes}</g>${lids}
    <path d="${mouth}" fill="none" stroke="${eye}" stroke-width="5.5" stroke-linecap="round"/>
    ${lock ? '<circle cx="120" cy="192" r="9" fill="#16291F"/><path d="M116 194h8l4 24h-16z" fill="#16291F"/>' : ''}${mark}${sleep}</g></g></svg>`
}

const BRANCHES = [
  ['M173 300Q150 262 116 240', 112, 236, 36], ['M175 290Q205 258 234 234', 236, 230, 36], ['M171 268Q130 222 96 188', 92, 184, 34],
  ['M176 262Q222 214 250 180', 254, 176, 34], ['M172 250Q160 210 144 176', 142, 172, 42], ['M175 240Q192 196 204 166', 205, 160, 42],
  ['M173 240Q176 170 172 118', 172, 112, 46],
]
const LEAVES = { 0: ['#2F5D46', '#4C7F58', '#7FA870'], 7: ['#C96A45', '#E08C5F', '#F4B78C'], 14: ['#D99A2B', '#EDB84C', '#F8D98A'], 30: ['#C9548A', '#E684AC', '#F7BCD0'] }

function tree(growth, { goal = 0, ghosts = false } = {}) {
  const [dark, middle, light] = LEAVES[goal]
  let wood = '', green = ''
  BRANCHES.forEach(([path, x, y, r], i) => {
    const part = Math.min(1, Math.max(0, growth * 7 - i + 1e-4))
    if (part > .01) {
      const s = .35 + .65 * part
      wood += `<path d="${path}" pathLength="1" stroke-dasharray="${part} 2" fill="none" stroke="#6B4A35" stroke-width="6" stroke-linecap="round"/>`
      green += `<circle cx="${x}" cy="${y}" r="${r * s}" fill="${dark}"/><circle cx="${x - r * .12 * s}" cy="${y - r * .16 * s}" r="${r * .76 * s}" fill="${middle}"/><circle cx="${x - r * .26 * s}" cy="${y - r * .34 * s}" r="${r * .4 * s}" fill="${light}"/>`
    } else if (ghosts) {
      green += `<circle cx="${x}" cy="${y}" r="${r - 3}" fill="none" stroke="${INK}" stroke-opacity=".45" stroke-width="2" stroke-linecap="round" stroke-dasharray="3 7"/>`
    }
  })
  return `<path d="M158 378Q168 328 167 288Q168 254 173 236Q178 254 179 288Q178 328 190 378z" fill="#6B4A35"/>${wood}${green}`
}

/// Hills with a sun that goes down. Drawn in a box of w by h. `lift` makes room for text below.
function scenery(w, h, sun, growth = 0, treeX = .08, lift = 0) {
  const y = part => (part - lift) * h
  const wave = (a, b, c, d, e, color) => `<path d="M0 ${y(a)}Q${w / 4} ${y(b)} ${w / 2} ${y(c)}Q${w * .75} ${y(d)} ${w} ${y(e)}V${h}H0z" fill="${color}"/>`
  const s = w * .42 / 346
  return `<rect width="${w}" height="${h}" fill="#FBE9C6"/><circle class="sun" cx="${w * .63}" cy="${y(.56) - h * (.32 - lift * .6) * sun}" r="${w * .14}" fill="#F2C879"/>
    ${wave(.55, .48, .53, .58, .49, '#9DB98E')}${wave(.66, .6, .65, .7, .63, '#5F8A63')}
    ${growth > 0 ? `<g transform="translate(${w * treeX} ${y(.655) - 378 * s}) scale(${s})">${tree(growth)}</g>` : ''}
    <rect y="${y(.66)}" width="${w}" height="${h * (.34 - lift)}" fill="url(#ground)"/><rect y="${h * (1 - lift * 2) - 1}" width="${w}" height="${h * lift * 2 + 1}" fill="${lift ? FOREST : 'none'}"/>`
}
const GROUND = '<linearGradient id="ground" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#2F5D46" stop-opacity="0"/><stop offset="1" stop-color="#2F5D46"/></linearGradient>'

function openKeyhole(sun, growth) {
  return `<svg class="knox" viewBox="0 0 240 280" role="img" aria-label="An open keyhole with sunny hills behind it"><defs>${GROUND}<clipPath id="hole"><path d="${KEYHOLE}"/></clipPath></defs>
    <g clip-path="url(#hole)">${scenery(240, 280, sun, growth, .27)}</g><path d="${KEYHOLE}" fill="none" stroke="${FOREST}" stroke-width="11" stroke-linejoin="round"/></svg>`
}

function landscape(content) {
  return `<svg viewBox="0 0 346 399" role="img" aria-label="Hills with your trees"><rect width="346" height="399" fill="#FBE9C6"/><circle cx="286" cy="66" r="30" fill="#F2C879"/>
    <path d="M0 306Q90 260 190 292Q290 324 350 270V399H0z" fill="#9DB98E"/><path d="M0 358Q110 332 200 354Q290 376 350 346V399H0z" fill="#5F8A63"/>${content}</svg>`
}

const KEY = '<rect x="-4" y="-6" width="64" height="12" rx="5" fill="#E0AE55"/><path d="M36 4h9v15h-9zM50 4h9v11h-9z" fill="#E0AE55"/><circle cx="-22" cy="0" r="18.5" fill="none" stroke="#F2C879" stroke-width="13"/>'
const MOON = '<svg viewBox="0 0 250 160" height="140" style="margin:16px auto" aria-hidden="true"><path d="M15 140A110 110 0 0 1 235 140" stroke="#4A7A5F" stroke-width="10" fill="none" stroke-linecap="round"/><circle cx="15" cy="140" r="13" fill="#F2C879"/><circle cx="235" cy="140" r="13" fill="#F2C879"/><path d="M118 66a34 34 0 1 0 38 46a30 30 0 0 1-38-46z" fill="#F2C879"/><g fill="#F2ECDF"><circle cx="74" cy="84" r="2.5"/><circle cx="182" cy="76" r="2.5"/><circle cx="168" cy="124" r="2.5"/></g></svg>'
const BELL = '<svg viewBox="0 0 170 170" height="150" style="margin:18px auto" aria-hidden="true"><circle cx="85" cy="92" r="58" fill="#FFFDF8" stroke="#2F5D46" stroke-width="9"/><path d="M85 60v34l22 14" stroke="#2F5D46" stroke-width="8" fill="none" stroke-linecap="round" stroke-linejoin="round"/><path d="M22 52a34 34 0 0 1 30-28M148 52a34 34 0 0 0-30-28" stroke="#F2C879" stroke-width="11" fill="none" stroke-linecap="round"/></svg>'
