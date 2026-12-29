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

// Pictures are lists of shapes in a box of 100 by 100: [color, x, y, x, y, …] is an area, [color, x, y, radius] a disc.
// App/Screens/Pictures.swift is made from them by docs/art/pictures.js.
const windows = (x, y, columns, rows, dark = []) => Array.from({ length: columns * rows }, (_, i) => i).filter(i => !dark.includes(i))
  .map(i => { const a = x + i % columns * 7, b = y + Math.floor(i / columns) * 10; return ['#FBD98A', a, b, a + 4, b, a + 4, b + 5, a, b + 5] })
const PLACES = {
  hills: { name: 'Sunny hills', price: 0, sky: '#FBE9C6', sun: '#F2C879', far: '#9DB98E', near: '#5F8A63', deep: '#2F5D46', art: [] },
  seaside: { name: 'Seaside', price: 5, sky: '#FCE6CF', sun: '#F4A973', far: '#86C1C0', near: '#3F8F99', deep: '#23565F', art: [
    ['#6B4A35', 49, 12, 52, 12, 52, 80, 49, 80], ['#FFFDF8', 55, 16, 88, 70, 55, 70], ['#F3D9BC', 46, 26, 46, 70, 20, 70], ['#C2603A', 52, 12, 66, 7, 52, 3],
    ['#C2603A', 12, 76, 92, 76, 80, 96, 24, 96], ['#9C4629', 16, 83, 88, 83, 80, 96, 24, 96]] },
  snow: { name: 'Snowy peaks', price: 8, sky: '#DCE8F1', sun: '#F8E2B0', far: '#B7CBDC', near: '#86A6C0', deep: '#38566F', art: [
    ['#7C93AB', 62, 34, 112, 104, 16, 104], ['#FFFDF8', 62, 34, 78, 56, 69, 53, 62, 62, 55, 53, 47, 57], ['#5F7890', 26, 8, 78, 104, -26, 104], ['#6E88A1', 26, 8, 30, 104, -26, 104],
    ['#FFFDF8', 26, 8, 43, 39, 34, 35, 27, 46, 18, 35, 9, 39]] },
  desert: { name: 'Desert', price: 8, sky: '#FBDDB0', sun: '#E98F55', far: '#E3AC72', near: '#C47E4C', deep: '#74402A', art: [
    ['#3F7356', 44, 22, 58, 22, 58, 100, 44, 100], ['#3F7356', 51, 22, 7], ['#3F7356', 26, 58, 48, 58, 48, 68, 26, 68], ['#3F7356', 21, 42, 31, 42, 31, 63, 21, 63], ['#3F7356', 26, 42, 5], ['#3F7356', 26, 63, 5],
    ['#3F7356', 54, 46, 75, 46, 75, 56, 54, 56], ['#3F7356', 70, 28, 80, 28, 80, 51, 70, 51], ['#3F7356', 75, 28, 5], ['#3F7356', 75, 51, 5], ['#5C9272', 47, 24, 50, 24, 50, 96, 47, 96], ['#E0718C', 51, 14, 5]] },
  city: { name: 'City at night', price: 12, sky: '#2A3564', sun: '#FBE7AE', far: '#46548F', near: '#2F3B70', deep: '#1B2349', isNight: true, art: [
    ['#1B2349', -8, 52, 20, 52, 20, 104, -8, 104], ['#222C59', 22, 14, 50, 14, 50, 104, 22, 104], ['#222C59', 35, 0, 37, 0, 37, 14, 35, 14], ['#1B2349', 52, 38, 80, 38, 80, 104, 52, 104], ['#222C59', 82, 60, 106, 60, 106, 104, 82, 104],
    ...windows(-3, 59, 3, 3, [1, 5]), ...windows(27, 21, 3, 6, [0, 4, 8, 9, 14]), ...windows(57, 45, 3, 4, [2, 3, 7]), ...windows(87, 67, 2, 2, [1])] },
  moon: { name: 'The Moon', price: 15, sky: '#171B30', sun: '#6DAFD4', land: '#8CC29A', far: '#B1B3C0', near: '#838698', deep: '#3D4053', isNight: true, art: [
    ['#C2603A', 34, 62, 18, 88, 34, 84], ['#C2603A', 62, 62, 78, 88, 62, 84], ['#F2C879', 40, 88, 56, 88, 48, 104], ['#FFFDF8', 48, 8, 58, 26, 63, 48, 62, 88, 34, 88, 33, 48, 38, 26], ['#C2603A', 48, 8, 58, 26, 38, 26], ['#2A3564', 48, 48, 9], ['#86C1C0', 48, 48, 6]] },
}
const VISITORS = [
  { name: 'a hot air balloon', x: .3, y: .3, art: [['#C2603A', 50, 36, 34], ['#C2603A', 20, 52, 80, 52, 60, 76, 40, 76], ['#F2C879', 50, 36, 17], ['#F2C879', 34, 36, 66, 36, 56, 76, 44, 76], ['#F2C879', 40, 10, 60, 10, 66, 36, 34, 36], ['#6B4A35', 41, 76, 43, 76, 45, 86, 43, 86], ['#6B4A35', 57, 76, 59, 76, 57, 86, 55, 86], ['#6B4A35', 41, 85, 59, 85, 56, 99, 44, 99]] },
  { name: 'three birds', x: .47, y: .2, art: [[0, 30, .5], [50, 8, .42], [58, 52, .34]].flatMap(([x, y, s]) => [[0, 20, 22, 4, 50, 26, 50, 34, 22, 14], [100, 20, 78, 4, 50, 26, 50, 34, 78, 14]].map(p => ['#8C8474', ...p.map((v, i) => +((i % 2 ? y : x) + v * s).toFixed(1))])) },
  { name: 'a kite', x: .73, y: .43, art: [['#E0718C', 56, 2, 84, 30, 56, 62, 28, 30], ['#F2C879', 56, 2, 84, 30, 56, 30], ['#F2C879', 28, 30, 56, 30, 56, 62], ['#FFFDF8', 55, 62, 57, 62, 44, 98, 42, 97], ['#E0718C', 44, 74, 58, 80, 58, 72, 44, 82]] },
]
const picture = pieces => pieces.map(([color, ...n]) => n.length === 3 ? `<circle cx="${n[0]}" cy="${n[1]}" r="${n[2]}" fill="${color}"/>` : `<path d="M${n.join(' ')}z" fill="${color}"/>`).join('')
const STARS = [[.12, .2], [.3, .1], [.44, .25], [.55, .06], [.72, .1], [.85, .24], [.2, .38], [.8, .4], [.92, .12]]

/// Hills with a sun that goes down. Drawn in a box of w by h. `lift` makes room for text below.
function scenery(w, h, sun, { place = 'hills', visitors = 0, x = .08, lift = 0 } = {}) {
  const p = PLACES[place], y = part => (part - lift) * h, cx = w * .63, cy = y(.56) - h * (.32 - lift * .6) * sun
  const wave = (a, b, c, d, e, color) => `<path d="M0 ${y(a)}Q${w / 4} ${y(b)} ${w / 2} ${y(c)}Q${w * .75} ${y(d)} ${w} ${y(e)}V${h}H0z" fill="${color}"/>`
  const s = w * .42 / 100, v = w * .15 / 100, id = `${place}-${Math.round(w)}`
  return `<linearGradient id="${id}" x2="0" y2="1"><stop stop-color="${p.deep}" stop-opacity="0"/><stop offset="1" stop-color="${p.deep}"/></linearGradient>
    <rect width="${w}" height="${h}" fill="${p.sky}"/>${p.isNight ? STARS.map(([a, b], i) => `<circle cx="${a * w}" cy="${b * h * (1 - lift * 1.6)}" r="${w * (i % 2 ? .005 : .008)}" fill="#FBE7AE"/>`).join('') : ''}
    <g class="sun"><circle cx="${cx}" cy="${cy}" r="${w * .14}" fill="${p.sun}"/>${p.land ? `<circle cx="${cx - w * .04}" cy="${cy - w * .04}" r="${w * .06}" fill="${p.land}"/><circle cx="${cx + w * .06}" cy="${cy + w * .05}" r="${w * .035}" fill="${p.land}"/>` : ''}</g>
    ${wave(.55, .48, .53, .58, .49, p.far)}<g transform="translate(${w * x} ${y(.665) - 100 * s}) scale(${s})">${picture(p.art)}</g>${wave(.66, .6, .65, .7, .63, p.near)}
    ${VISITORS.slice(0, visitors).map(o => `<g transform="translate(${w * o.x - 50 * v} ${h * (o.y - lift * .75) - 50 * v}) scale(${v})"><g class="floats">${picture(o.art)}</g></g>`).join('')}
    <rect y="${y(.66)}" width="${w}" height="${h * (.34 - lift)}" fill="url(#${id})"/><rect y="${h * (1 - lift * 2) - 1}" width="${w}" height="${h * lift * 2 + 1}" fill="${lift ? p.deep : 'none'}"/>`
}

let holes = 0
function openKeyhole(sun, { tint = FOREST, ...view } = {}) {
  const id = 'hole' + ++holes
  return `<svg class="knox" viewBox="0 0 240 280" role="img" aria-label="An open keyhole with ${PLACES[view.place || 'hills'].name} behind it"><defs><clipPath id="${id}"><path d="${KEYHOLE}"/></clipPath></defs>
    <g clip-path="url(#${id})">${scenery(240, 280, sun, { x: .27, ...view })}</g><path d="${KEYHOLE}" fill="none" stroke="${tint}" stroke-width="11" stroke-linejoin="round"/></svg>`
}
const COATS = { forest: FOREST, clay: '#8F4630', ocean: '#285C78', plum: '#6A3F62' }

const KEY = '<rect x="-4" y="-6" width="64" height="12" rx="5" fill="#E0AE55"/><path d="M36 4h9v15h-9zM50 4h9v11h-9z" fill="#E0AE55"/><circle cx="-22" cy="0" r="18.5" fill="none" stroke="#F2C879" stroke-width="13"/>'
const MOON = '<svg viewBox="0 0 250 160" height="140" style="margin:16px auto" aria-hidden="true"><path d="M15 140A110 110 0 0 1 235 140" stroke="#4A7A5F" stroke-width="10" fill="none" stroke-linecap="round"/><circle cx="15" cy="140" r="13" fill="#F2C879"/><circle cx="235" cy="140" r="13" fill="#F2C879"/><path d="M118 66a34 34 0 1 0 38 46a30 30 0 0 1-38-46z" fill="#F2C879"/><g fill="#F2ECDF"><circle cx="74" cy="84" r="2.5"/><circle cx="182" cy="76" r="2.5"/><circle cx="168" cy="124" r="2.5"/></g></svg>'
const BELL = '<svg viewBox="0 0 170 170" height="150" style="margin:18px auto" aria-hidden="true"><circle cx="85" cy="92" r="58" fill="#FFFDF8" stroke="#2F5D46" stroke-width="9"/><path d="M85 60v34l22 14" stroke="#2F5D46" stroke-width="8" fill="none" stroke-linecap="round" stroke-linejoin="round"/><path d="M22 52a34 34 0 0 1 30-28M148 52a34 34 0 0 0-30-28" stroke="#F2C879" stroke-width="11" fill="none" stroke-linecap="round"/></svg>'
