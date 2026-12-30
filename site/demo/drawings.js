'use strict'
// The same shapes as in the app.
const KEYHOLE = 'M120 22a80 80 0 0 1 46 145l26 66q4 13-10 13H58q-14 0-10-13l26-66A80 80 0 0 1 120 22z'
const FOREST = '#2F5D46', INK = '#1F2A22', FIELD = '#FFFDF8', SAND = '#F2ECDF'

function knox(mood = 'listening', { badge, costume, lock, tint = FOREST, eye = FIELD, pupil = INK } = {}) {
  let eyes = '', lids = ''
  const wear = COSTUMES[costume], layer = part => wear ? `<g transform="translate(0 -80)">${picture(wear[part])}</g>` : ''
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
      lids += `<path d="M${x - 23} 72h46v${side < 0 ? 22 : 14}l-46 ${side < 0 ? -8 : 8}z" fill="${wear?.mask || tint}"/>`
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
    <g class="all"><g class="sway">${layer('back')}<path d="${KEYHOLE}" fill="${tint}"/>${wear ? `<clipPath id="body"><path d="${KEYHOLE}"/></clipPath><g clip-path="url(#body)">${layer('suit')}</g>` : ''}
    <path d="M122 38a64 64 0 0 1 34 117" fill="none" stroke="#fff" stroke-opacity=".16" stroke-width="5" stroke-linecap="round"/>
    <g class="eyes">${eyes}</g>${lids}
    <path d="${mouth}" fill="none" stroke="${eye}" stroke-width="5.5" stroke-linecap="round"/>
    ${layer('front')}${lock ? '<circle cx="120" cy="192" r="9" fill="#16291F"/><path d="M116 194h8l4 24h-16z" fill="#16291F"/>' : ''}${mark}${sleep}</g></g></svg>`
}

// Pictures are lists of shapes in a box of 100 by 100: [color, x, y, x, y, …] is an area, [color, x, y, radius] a disc.
// App/Screens/Pictures.swift is made from them by docs/art/pictures.js.
const windows = (x, y, columns, rows, dark = []) => Array.from({ length: columns * rows }, (_, i) => i).filter(i => !dark.includes(i))
  .map(i => { const a = x + i % columns * 7, b = y + Math.floor(i / columns) * 10; return ['#FBD98A', a, b, a + 4, b, a + 4, b + 5, a, b + 5] })
const turn = (cx, cy, r, from, to, steps = 24) => Array.from({ length: steps + 1 }, (_, i) => { const a = (from + (to - from) * i / steps) * Math.PI / 180; return [+(cx + r * Math.cos(a)).toFixed(1), +(cy + r * Math.sin(a)).toFixed(1)] })
const ring = (color, cx, cy, inner, outer, from = 0, to = 360, steps = 32) => [color, ...turn(cx, cy, outer, from, to, steps).flat(), ...turn(cx, cy, inner, from, to, steps).reverse().flat()]
const oval = (color, cx, cy, rx, ry) => [color, ...turn(0, 0, 1, 0, 345, 23).flatMap((_, i) => { const a = i * 15 * Math.PI / 180; return [+(cx + rx * Math.cos(a)).toFixed(1), +(cy + ry * Math.sin(a)).toFixed(1)] })]
/// Costumes in a box of 240 by 360 that starts 80 above Knox. `back` is behind the body, `suit` is cut to
/// its shape and lies under the face, `front` is on top. `mask` is the color around the eyes.
const flip = art => art.map(([color, ...n]) => n.length === 3 ? [color, 240 - n[0], n[1], n[2]] : [color, ...n.map((v, i) => i % 2 ? v : 240 - v)])
const both = (...art) => [...art, ...flip(art)]
const star = (color, x, y, s) => [color, ...Array.from({ length: 10 }, (_, i) => { const a = (i * 36 - 90) * Math.PI / 180, q = i % 2 ? s * .45 : s; return [+(x + q * Math.cos(a)).toFixed(1), +(y + q * Math.sin(a)).toFixed(1)] }).flat()]
const body = color => [color, 30, 245, 210, 245, 210, 330, 30, 330]
const cap = (color, to) => [color, 30, 90, 210, 90, 210, to, 30, to]
const COSTUMES = {
  explorer: { name: 'Explorer', rank: 'common', back: [], suit: [body('#E3C993'), ...both(['#8A6B3E', 30, 245, 98, 245, 92, 330, 30, 330], ['#6B4A35', 62, 284, 86, 284, 84, 306, 58, 306], ['#C9A66B', 60, 284, 86, 284, 85.5, 291, 59, 291])],
    front: [['#C2603A', 80, 240, 120, 250, 160, 240, 152, 258, 120, 282, 88, 258], ['#F2C879', 120, 260, 5], oval('#A9803F', 120, 130, 98, 15), oval('#C9A66B', 120, 127, 98, 14), ['#C9A66B', ...turn(120, 118, 46, 180, 360).flat(), 166, 126, 120, 134, 74, 126], ['#6B4A35', 74, 112, 166, 112, 167, 126, 120, 134, 73, 126]] },
  chef: { name: 'Chef', rank: 'common', back: [], suit: [body('#FFFDF8'), ['#E4DFD0', 118, 250, 122, 250, 122, 330, 118, 330], ...both(['#1F2A22', 102, 276, 4], ['#1F2A22', 100, 294, 4], ['#1F2A22', 98, 312, 4])],
    front: [['#C2603A', 78, 240, 120, 250, 162, 240, 158, 256, 132, 262, 140, 280, 120, 268, 100, 280, 108, 262, 82, 256], ['#E4DFD0', 84, 76, 27], ['#E4DFD0', 156, 76, 27], ['#FFFDF8', 88, 72, 26], ['#FFFDF8', 152, 72, 26], ['#FFFDF8', 120, 58, 34], ['#FFFDF8', 80, 82, 160, 82, 164, 126, 120, 134, 76, 126], ['#E4DFD0', 77, 112, 163, 112, 164, 126, 120, 134, 76, 126]] },
  pirate: { name: 'Pirate', rank: 'common', back: [], suit: [body('#FFFDF8'), ...[256, 274, 292, 310].map(y => ['#C2603A', 30, y, 210, y, 210, y + 8, 30, y + 8]), ...both(['#2A3564', 30, 245, 94, 245, 84, 330, 30, 330], ['#F2C879', 90, 245, 95, 245, 85, 330, 80, 330], ['#F2C879', 78, 268, 3.5], ['#F2C879', 74, 286, 3.5]), ['#6B4A35', 30, 302, 210, 302, 210, 314, 30, 314], ['#F2C879', 108, 299, 132, 299, 132, 317, 108, 317], ['#6B4A35', 113, 304, 127, 304, 127, 312, 113, 312]],
    front: [['#F2C879', 22, 136, 46, 92, 84, 76, 120, 62, 156, 76, 194, 92, 218, 136, 170, 122, 120, 117, 70, 122], ['#1F2A22', 28, 131, 50, 97, 86, 82, 120, 68, 154, 82, 190, 97, 212, 131, 170, 117, 120, 112, 70, 117], ['#FFFDF8', 120, 90, 11], ['#FFFDF8', 113, 96, 127, 96, 126, 106, 114, 106], ['#1F2A22', 116, 90, 2.6], ['#1F2A22', 124, 90, 2.6]] },
  detective: { name: 'Detective', rank: 'common', back: [], suit: [body('#C9A66B'), ['#A9803F', 116, 262, 124, 262, 124, 330, 116, 330], ['#8A6B3E', 30, 290, 210, 290, 210, 302, 30, 302], ['#F2C879', 111, 288, 129, 288, 129, 304, 111, 304], ...both(['#6B4A35', 102, 276, 3.5], ['#6B4A35', 100, 316, 3.5])],
    front: [...both(['#B08F56', 74, 238, 112, 250, 106, 282, 84, 268, 60, 262]), oval('#7E6236', 120, 133, 92, 14), ['#9C7A4A', ...turn(120, 124, 60, 180, 360).flat(), 180, 128, 120, 136, 60, 128], ...[82, 101, 120, 139, 158].map(x => ['#7E6236', x - 1.5, 84 + Math.abs(x - 120) * .45, x + 1.5, 84 + Math.abs(x - 120) * .45, x + 1.5, 130, x - 1.5, 130]), ['#C2603A', 60, 118, 120, 126, 180, 118, 180, 129, 120, 137, 60, 129], ['#7E6236', 104, 58, 120, 68, 136, 58, 134, 74, 120, 69, 106, 74], ['#6B4A35', 206, 300, 213, 296, 228, 324, 221, 328], ['#CFE6EA', 199, 283, 17], ring('#6B4A35', 199, 283, 15, 21)] },
  diver: { name: 'Deep diver', rank: 'common', back: [['#8F5A2E', 112, 60, 128, 60, 128, 92, 112, 92], ['#CFE6EA', 206, 84, 8], ['#CFE6EA', 222, 62, 5], ['#CFE6EA', 212, 44, 3.5]], suit: [body('#E0A83A'), ['#B9832B', 30, 298, 210, 298, 210, 311, 30, 311], ...both(['#5F6B73', 78, 294, 94, 294, 94, 315, 78, 315]), ['#5F6B73', 111, 294, 129, 294, 129, 315, 111, 315]],
    front: [ring('#C07B45', 120, 182, 82, 100, 0, 360, 60), ring('#DE9F68', 120, 182, 82, 86, 0, 360, 60), ...Array.from({ length: 12 }, (_, i) => ['#8F5A2E', +(120 + 93 * Math.cos((i * 30 + 15) * Math.PI / 180)).toFixed(1), +(182 + 93 * Math.sin((i * 30 + 15) * Math.PI / 180)).toFixed(1), 3.2]), ['#C07B45', 62, 254, 178, 254, 192, 278, 48, 278], ['#DE9F68', 62, 254, 178, 254, 181, 260, 59, 260], ...[68, 94, 120, 146, 172].map(x => ['#8F5A2E', x, 270, 3.2])] },
  ninja: { name: 'Ninja', rank: 'rare', back: [['#C2603A', 192, 138, 236, 118, 232, 138, 196, 152], ['#9C4629', 192, 144, 234, 150, 222, 166, 194, 154]], suit: [cap('#2B2F3A', 148), ['#2B2F3A', 30, 206, 210, 206, 210, 330, 30, 330], ['#454B5C', 72, 245, 92, 245, 150, 330, 126, 330], ['#454B5C', 168, 245, 148, 245, 90, 330, 114, 330], ['#C2603A', 30, 288, 210, 288, 210, 302, 30, 302], ['#C2603A', 30, 134, 210, 134, 210, 149, 30, 149], ['#DDE1EC', 98, 131, 142, 131, 142, 152, 98, 152], ['#8D95AB', 120, 141.5, 6]], front: [] },
  viking: { name: 'Viking', rank: 'rare', back: [['#6B4A35', 66, 234, 174, 234, 214, 318, 200, 326, 188, 318, 172, 328, 68, 328, 52, 318, 40, 326, 26, 318]], suit: [body('#5B7A8C'), ['#6B4A35', 30, 300, 210, 300, 210, 313, 30, 313], ['#F2C879', 120, 306, 10], ['#C98F22', 120, 306, 5]],
    front: [...both(['#FFFDF8', 52, 142, 22, 126, 10, 96, 14, 66, 28, 92, 44, 108, 62, 116], ['#E4DFD0', 14, 66, 28, 92, 24, 98, 12, 80]), ['#B4BACB', ...turn(120, 182, 82, 208, 332, 30).flat(), 120, 148], ['#8D95AB', 113, 100, 127, 100, 127, 150, 113, 150], ['#C98F22', 44, 144, 120, 134, 196, 144, 197, 156, 120, 147, 43, 156], ...[62, 91, 149, 178].map(x => ['#FBE29A', x, 148.5, 3]), ['#C2703A', 48, 206, 70, 222, 96, 230, 120, 226, 144, 230, 170, 222, 192, 206, 182, 246, 160, 262, 150, 286, 138, 268, 120, 300, 102, 268, 90, 286, 80, 262, 58, 246], ['#A5572A', 111, 270, 120, 300, 129, 270, 120, 252], ['#F2C879', 113, 276, 127, 276, 125, 283, 115, 283]] },
  knight: { name: 'Knight', rank: 'rare', back: [['#C2603A', 116, 100, 106, 62, 132, 30, 172, 28, 204, 58, 210, 92, 186, 70, 160, 66, 140, 78, 134, 102]], suit: [body('#B4BACB'), ['#8D95AB', 30, 268, 120, 282, 210, 268, 210, 273, 120, 287, 30, 273], ['#8D95AB', 30, 296, 120, 310, 210, 296, 210, 301, 120, 315, 30, 301]],
    front: [['#C9CDDA', ...turn(120, 182, 85, 205, 335, 30).flat(), 196, 152, 120, 142, 44, 152], ['#8D95AB', 40, 148, 120, 136, 200, 148, 201, 158, 120, 147, 39, 158], ['#DDE1EC', 114, 98, 126, 98, 126, 140, 114, 140], ...both(['#B4BACB', 36, 156, 52, 156, 60, 222, 76, 250, 58, 244, 40, 216], ['#8D95AB', 46, 172, 3], ['#8D95AB', 50, 204, 3]), ['#C2603A', 104, 256, 136, 256, 136, 280, 120, 294, 104, 280], ['#F2C879', 117, 259, 123, 259, 123, 287, 117, 287], ['#F2C879', 107, 267, 133, 267, 133, 273, 107, 273]] },
  racer: { name: 'Lightning', rank: 'rare', mask: '#F2B93B', back: [], suit: [cap('#F2B93B', 204), body('#F2B93B'), ...both(['#C2603A', 30, 245, 70, 245, 62, 330, 30, 330]), ['#1F2A22', 30, 306, 210, 306, 210, 315, 30, 315]],
    front: [...both(['#C2603A', 44, 142, 8, 112, 28, 146, 10, 146, 40, 172]), ring('#1F2A22', 91, 176, 22, 30), ring('#1F2A22', 149, 176, 22, 30), ['#FFFDF8', 128, 248, 98, 278, 116, 278, 108, 302, 142, 268, 124, 268]] },
  robot: { name: 'Robot', rank: 'rare', mask: '#22304E', back: [['#5F6B73', 26, 160, 44, 154, 44, 210, 26, 204], ['#5F6B73', 214, 160, 196, 154, 196, 210, 214, 204], ['#5F6B73', 117, 58, 123, 58, 123, 94, 117, 94], ['#8CE0B0', 120, 54, 9]],
    suit: [cap('#A9BAC2', 204), ['#22304E', 58, 146, 182, 146, 190, 156, 190, 196, 182, 204, 58, 204, 50, 196, 50, 156], ['#8FA3AD', 30, 118, 210, 118, 210, 123, 30, 123], body('#A9BAC2'), ['#8FA3AD', 30, 318, 210, 318, 210, 330, 30, 330], ['#22304E', 90, 264, 150, 264, 150, 306, 90, 306], ['#8CE0B0', 96, 286, 108, 286, 114, 272, 122, 298, 128, 286, 144, 286, 144, 290, 130, 290, 122, 306, 113, 281, 110, 290, 96, 290]], front: [['#8FA3AD', 72, 240, 168, 240, 172, 254, 68, 254], ...[82, 101, 120, 139, 158].map(x => ['#5F6B73', x, 247, 2.8])] },
  hero: { name: 'Superhero', rank: 'epic', mask: '#16384C', back: [['#C2603A', 70, 236, 170, 236, 230, 332, 176, 324, 120, 336, 64, 324, 10, 332], ['#9C4629', 70, 236, 100, 240, 64, 324, 38, 328], ['#9C4629', 170, 236, 140, 240, 176, 324, 202, 328]],
    suit: [cap('#2F7FA3', 146), ['#16384C', 30, 140, 90, 146, 120, 152, 150, 146, 210, 140, 210, 196, 150, 204, 120, 194, 90, 204, 30, 196], body('#2F7FA3'), ['#F2C879', 30, 304, 210, 304, 210, 315, 30, 315], ['#C2603A', 30, 315, 210, 315, 210, 330, 30, 330]],
    front: [['#C2603A', 72, 238, 120, 248, 168, 238, 172, 250, 120, 260, 68, 250], ['#F2C879', 120, 254, 146, 262, 140, 286, 120, 300, 100, 286, 94, 262], ['#16384C', 120, 271, 7], ['#16384C', 117, 272, 123, 272, 127, 289, 113, 289]] },
  wizard: { name: 'Wizard', rank: 'epic', back: [['#2A3564', 74, 240, 166, 240, 216, 332, 24, 332]], suit: [body('#3B4A86'), ['#2A3564', 104, 245, 136, 245, 148, 330, 92, 330], star('#FBE7AE', 76, 290, 7), star('#FBE7AE', 166, 276, 6), star('#FBE7AE', 170, 312, 7), star('#FBE7AE', 66, 316, 5)],
    front: [['#F2C879', 74, 240, 120, 249, 166, 240, 170, 250, 120, 260, 70, 250], ['#E0AE55', 120, 272, 8], oval('#2A3564', 120, 130, 100, 15), ['#3B4A86', 72, 126, 96, 72, 108, 34, 138, 6, 134, 34, 146, 78, 168, 126, 120, 134], ['#2A3564', 134, 34, 146, 78, 168, 126, 140, 131, 130, 80, 124, 24, 138, 6], ['#F2C879', 74, 118, 120, 126, 166, 118, 169, 128, 120, 137, 71, 128], star('#FBE7AE', 104, 96, 9), star('#FBE7AE', 130, 60, 7), star('#FBE7AE', 146, 104, 6)] },
  samurai: { name: 'Samurai', rank: 'epic', back: [['#5E1F24', 34, 176, 60, 160, 180, 160, 206, 176, 222, 238, 18, 238]], suit: [body('#8E2F3F'), ...[262, 282, 302].map(y => ['#2B2F3A', 30, y, 210, y, 210, y + 9, 30, y + 9]), ['#F2C879', 30, 318, 210, 318, 210, 322, 30, 322]],
    front: [...both(['#2B2F3A', 44, 240, 78, 244, 66, 288, 22, 280], ['#C2603A', 41, 251, 76, 256, 74, 262, 38, 257], ['#C2603A', 34, 266, 71, 272, 69, 278, 31, 272], ['#2B2F3A', 50, 142, 20, 176, 10, 222, 40, 214, 52, 178], ['#C2603A', 32, 172, 40, 176, 32, 206, 22, 208]), ['#2B2F3A', ...turn(120, 182, 84, 203, 337, 30).flat(), 198, 154, 120, 142, 42, 154], ...[92, 148].map(x => ['#454B5C', x - 2, 106, x + 2, 106, x + 2, 142, x - 2, 142]), ['#F2C879', 40, 146, 120, 134, 200, 146, 201, 157, 120, 146, 39, 157], ['#F2C879', 120, 130, 98, 116, 78, 84, 80, 46, 92, 78, 108, 98, 120, 104, 132, 98, 148, 78, 160, 46, 162, 84, 142, 116], ['#C2603A', 120, 122, 9]] },
  vampire: { name: 'Vampire', rank: 'epic', back: [['#1B1D28', 70, 240, 30, 214, 12, 134, 52, 168, 188, 168, 228, 134, 210, 214, 170, 240, 236, 326, 204, 318, 178, 334, 150, 322, 120, 336, 90, 322, 62, 334, 36, 318, 4, 326], ['#A8322B', 66, 236, 38, 210, 24, 154, 54, 176], ['#A8322B', 174, 236, 202, 210, 216, 154, 186, 176]],
    suit: [['#1B1D28', 30, 90, 210, 90, 210, 164, 186, 140, 156, 132, 120, 156, 84, 132, 54, 140, 30, 164], body('#2B2F3A'), ['#FFFDF8', 88, 245, 152, 245, 122, 330, 118, 330], ['#A8322B', 74, 245, 92, 245, 122, 330, 100, 330], ['#A8322B', 166, 245, 148, 245, 118, 330, 140, 330]], front: [['#A8322B', 120, 254, 96, 242, 96, 268], ['#A8322B', 120, 254, 144, 242, 144, 268], ['#7E211C', 120, 255, 6], ['#F2C879', 120, 284, 7], ['#A8322B', 120, 284, 4]] },
  pharaoh: { name: 'Pharaoh', rank: 'epic', back: [['#2A5C9A', 60, 120, 180, 120, 214, 170, 222, 262, 18, 262, 26, 170], ...[150, 174, 198, 222, 246].map(y => ['#F2C879', 30 - (y - 150) / 9, y, 210 + (y - 150) / 9, y, 211 + (y - 150) / 9, y + 11, 29 - (y - 150) / 9, y + 11])], suit: [body('#FFFDF8'), ['#F2C879', 30, 296, 210, 296, 210, 307, 30, 307], ['#2A5C9A', 108, 296, 132, 296, 138, 330, 102, 330], ['#F2C879', 117, 296, 123, 296, 124, 330, 116, 330]],
    front: [['#2A5C9A', ...turn(120, 182, 82, 202, 338, 30).flat(), 120, 140], ...[206, 226, 246, 270, 290, 310].map(a => ['#F2C879', ...turn(120, 182, 82, a, a + 9, 4).flat(), ...(a < 258 ? [120 - (258 - a) * .95, 145, 120 - (267 - a) * .95, 146] : [120 + (a - 261) * .95, 146, 120 + (a - 270) * .95, 145])]), ['#F2C879', 42, 146, 120, 134, 198, 146, 199, 157, 120, 146, 41, 157], ['#F2C879', 113, 140, 110, 112, 120, 98, 130, 112, 127, 140], ['#C2603A', 120, 113, 4.5], ['#2A5C9A', 70, 238, 120, 250, 170, 238, 178, 256, 152, 276, 120, 283, 88, 276, 62, 256], ['#F2C879', 66, 247, 120, 260, 174, 247, 176, 253, 120, 267, 64, 253], ['#C2603A', 88, 270, 4], ['#C2603A', 120, 275, 4], ['#C2603A', 152, 270, 4]] },
  sorcerer: { name: 'Sorcerer', rank: 'legendary', back: [['#A8322B', 60, 256, 34, 236, 10, 160, 40, 176, 70, 236, 170, 236, 200, 176, 230, 160, 206, 236, 180, 256, 238, 330, 206, 326, 180, 340, 150, 330, 120, 342, 90, 330, 60, 340, 34, 326, 2, 330], ['#D25B45', 34, 232, 16, 168, 38, 180, 62, 236], ['#D25B45', 206, 232, 224, 168, 202, 180, 178, 236]],
    suit: [body('#28406B'), ['#3D5C93', 74, 245, 98, 245, 150, 330, 122, 330], ['#1B2C4E', 166, 245, 142, 245, 96, 330, 122, 330], ['#6B4A35', 30, 296, 210, 296, 210, 310, 30, 310], ...both(['#C9473C', 30, 245, 82, 245, 72, 330, 30, 330], ['#F2C879', 80, 245, 85, 245, 75, 330, 70, 330])],
    front: [...both(['#C9473C', 40, 214, 56, 224, 84, 246, 90, 258, 66, 252, 46, 236]), ['#E0AE55', 82, 248, 120, 258, 158, 248, 158, 252, 120, 262, 82, 252], ['#F2C879', 120, 266, 15], ['#8F6A24', 120, 266, 11], ['#8CE0B0', 120, 266, 7], ['#E0AE55', 105, 263, 135, 263, 135, 269, 105, 269], ['#8CE0B0', 120, 266, 5]] },
  astronaut: { name: 'Astronaut', rank: 'legendary', back: [['#8D95AB', 40, 252, 200, 252, 212, 318, 28, 318], ['#B4BACB', 117, 66, 123, 66, 123, 92, 117, 92], ['#C2603A', 120, 62, 8]], suit: [body('#DDE1EC'), ...both(['#C2603A', 30, 306, 76, 306, 74, 315, 30, 315], ['#2A3564', 30, 318, 74, 318, 73, 324, 30, 324]), ['#8D95AB', 94, 280, 146, 280, 146, 312, 94, 312], ['#C2603A', 104, 290, 4.5], ['#F2C879', 120, 290, 4.5], ['#8CC29A', 136, 290, 4.5], ['#FFFDF8', 100, 300, 140, 300, 140, 306, 100, 306]],
    front: [ring('#DDE1EC', 120, 182, 83, 99, 0, 360, 60), ring('#B4BACB', 120, 182, 83, 87, 0, 360, 60), ['#B4BACB', 14, 164, 24, 160, 24, 206, 14, 202], ['#B4BACB', 226, 164, 216, 160, 216, 206, 226, 202], ['#FFFDF8', 58, 256, 182, 256, 186, 272, 54, 272], ['#C2603A', 56, 262, 184, 262, 185, 267, 55, 267]] },
  king: { name: 'King', rank: 'legendary', back: [['#8E2F3F', 70, 236, 170, 236, 232, 332, 8, 332], ['#FFFDF8', 6, 324, 234, 324, 238, 338, 2, 338], ...[24, 56, 88, 120, 152, 184, 216].map(x => ['#1F2A22', x, 331, 2.6])], suit: [body('#8E2F3F'), ['#FFFDF8', 104, 245, 136, 245, 142, 330, 98, 330], ...[276, 294, 312].map((y, i) => ['#1F2A22', i % 2 ? 127 : 113, y, 3])],
    front: [['#FFFDF8', 70, 236, 120, 246, 170, 236, 184, 254, 150, 268, 120, 272, 90, 268, 56, 254], ...[[76, 252], [98, 259], [142, 259], [164, 252]].map(([x, y]) => ['#1F2A22', x, y, 3]), ['#F2C879', 120, 262, 8], ['#C2603A', 120, 262, 4], ['#E0AE55', 74, 126, 66, 74, 92, 98, 120, 60, 148, 98, 174, 74, 166, 126, 120, 135], ['#F2C879', 74, 114, 120, 122, 166, 114, 166, 126, 120, 135, 74, 126], ['#F2C879', 66, 72, 7], ['#F2C879', 120, 58, 8], ['#F2C879', 174, 72, 7], ['#C2603A', 120, 128, 5], ['#3F8F99', 94, 124, 4.5], ['#3F8F99', 146, 124, 4.5]] },
  dragon: { name: 'Dragon', rank: 'legendary', back: [...both(['#7E211C', 76, 256, 40, 190, 4, 152, 2, 212, 12, 268, 30, 256, 44, 276, 60, 268, 76, 288], ['#F0A14B', 68, 254, 40, 206, 14, 176, 12, 212, 18, 248, 32, 240, 46, 260, 60, 254]), ['#C2412F', 160, 312, 214, 316, 232, 290, 226, 334, 170, 336], ['#F2C879', 220, 296, 236, 270, 240, 300]],
    suit: [cap('#C2412F', 146), ['#C2412F', 30, 144, 74, 154, 50, 206, 74, 250, 30, 250], ['#C2412F', 210, 144, 166, 154, 190, 206, 166, 250, 210, 250], body('#C2412F'), ['#F2C879', 92, 245, 148, 245, 160, 330, 80, 330], ...[262, 280, 298, 316].map(y => ['#DDA83E', 76, y, 164, y, 164, y + 4, 76, y + 4])],
    front: [...both(['#F2C879', 66, 116, 40, 88, 38, 48, 60, 78, 88, 100], ['#DDA83E', 38, 48, 60, 78, 54, 84, 40, 66], ['#8E2A20', 44, 146, 14, 136, 24, 160, 12, 172, 42, 178]), ['#F0A14B', 104, 98, 120, 58, 136, 98], ['#F0A14B', 86, 104, 96, 74, 110, 97], ['#F0A14B', 154, 104, 144, 74, 130, 97], ['#8E2A20', 109, 128, 3.5], ['#8E2A20', 131, 128, 3.5]] },
  timekeeper: { name: 'Timekeeper', rank: 'mythic', back: [ring('#F2C879', 120, 176, 103, 113, 0, 360, 72), ring('#C98F22', 120, 176, 98, 101, 0, 360, 72), ...Array.from({ length: 12 }, (_, i) => { const a = i * 30 * Math.PI / 180; return [i % 3 ? '#FFFDF8' : '#6C4FA8', +(120 + 108 * Math.cos(a)).toFixed(1), +(176 + 108 * Math.sin(a)).toFixed(1), i % 3 ? 3 : 5.5] }), ['#FFFDF8', 66, 236, 174, 236, 236, 332, 200, 326, 160, 338, 120, 328, 80, 338, 40, 326, 4, 332], ...both(['#6C4FA8', 78, 240, 96, 240, 74, 332, 52, 330], ['#F2C879', 66, 236, 72, 236, 12, 331, 4, 332])],
    suit: [body('#3A2A66'), star('#FBE7AE', 74, 306, 5), star('#FBE7AE', 166, 310, 6), star('#FBE7AE', 92, 322, 4), star('#FBE7AE', 150, 262, 4), ['#F2C879', 30, 324, 210, 324, 210, 330, 30, 330]],
    front: [['#F2C879', 46, 140, 60, 104, 82, 118, 98, 80, 112, 104, 120, 60, 128, 104, 142, 80, 158, 118, 180, 104, 194, 140, 120, 128], ['#C98F22', 46, 134, 120, 121, 194, 134, 196, 143, 120, 131, 44, 143], star('#FFFDF8', 120, 106, 9), ['#6C4FA8', 84, 126, 4.5], ['#6C4FA8', 156, 126, 4.5], ['#F2C879', 70, 238, 120, 248, 170, 238, 184, 252, 120, 264, 56, 252], ['#C98F22', 120, 284, 25], ['#F2C879', 120, 284, 22], ['#FFFDF8', 120, 284, 17], ...[0, 90, 180, 270].map(a => ['#3A2A66', +(120 + 13 * Math.cos(a * Math.PI / 180)).toFixed(1), +(284 + 13 * Math.sin(a * Math.PI / 180)).toFixed(1), 1.6]), ['#3A2A66', 118.6, 285, 118.6, 272, 121.4, 272, 121.4, 285], ['#3A2A66', 119, 285.4, 128, 290, 129, 287.6, 120.4, 282.6], ['#6C4FA8', 120, 284, 2.6]] },
}
/// Costumes are bought with coins, and the finer ones only from a certain level.
const RANKS = {
  common: { name: 'Common', level: 1, price: 80, color: '#5F8A63' }, rare: { name: 'Rare', level: 10, price: 180, color: '#2F7FA3' },
  epic: { name: 'Epic', level: 20, price: 250, color: '#7A55B0' }, legendary: { name: 'Legendary', level: 30, price: 320, color: '#B9771F' }, mythic: { name: 'Mythic', level: 40, price: 950, color: '#B03A6B' },
}
const COIN = [['#C98F22', 50, 50, 48], ['#F2C879', 50, 50, 41], ['#FBE29A', 50, 50, 33], ['#C98F22', 50, 41, 12], ['#C98F22', 45, 45, 55, 45, 62, 72, 38, 72]]
const CHEST = [['#F2C879', 34, 34, 11], ['#FBE29A', 50, 28, 12], ['#F2C879', 66, 34, 11], ['#6B4A35', 10, 40, 90, 40, 90, 88, 10, 88], ['#8A6B3E', 6, 38, 94, 38, 94, 54, 6, 54], ['#F2C879', 20, 38, 28, 38, 28, 88, 20, 88], ['#F2C879', 72, 38, 80, 38, 80, 88, 72, 88], ['#F2C879', 41, 46, 59, 46, 59, 66, 41, 66], ['#6B4A35', 50, 54, 4], ['#6B4A35', 48, 54, 52, 54, 53, 62, 47, 62]]
const hasChest = n => n > 1 && n % 5 === 3 || n === 40
const levelCoins = n => n < 2 || n > 40 ? 0 : n === 40 ? 500 : 20 * Math.min(4, Math.floor((n - 1) / 10) + 1) * (hasChest(n) ? 5 : 1)
/// One for every ten levels, each in a finer metal. The last two shine.
const TITLES = [
  { metal: 'bronze', level: 10, name: 'Time Tamer', praise: 'Ten levels of good days, one after the other. Your time listens to you now.' },
  { metal: 'silver', level: 20, name: 'Guardian of Time', praise: 'Twenty levels. You did not get lucky, you kept going on the hard days too.' },
  { metal: 'gold', level: 30, name: 'Master of Time', praise: 'From the hills to Mars, all on your own feet. Be proud of this one.' },
  { metal: 'diamond', level: 40, name: 'Legend of Time', praise: 'You walked the whole path, down to the last star. There is nothing left that I could teach you.' },
]
const badge = t => `<span class="badge ${t.metal}">${t.name}</span>`
const PLACES = {
  hills: { name: 'Sunny hills', level: 1, sky: '#FBE9C6', sun: '#F2C879', far: '#9DB98E', near: '#5F8A63', deep: '#2F5D46', art: [] },
  seaside: { name: 'Seaside', level: 5, sky: '#FCE6CF', sun: '#F4A973', far: '#86C1C0', near: '#3F8F99', deep: '#23565F', art: [
    ['#6B4A35', 49, 12, 52, 12, 52, 80, 49, 80], ['#FFFDF8', 55, 16, 88, 70, 55, 70], ['#F3D9BC', 46, 26, 46, 70, 20, 70], ['#C2603A', 52, 12, 66, 7, 52, 3],
    ['#C2603A', 12, 76, 92, 76, 80, 96, 24, 96], ['#9C4629', 16, 83, 88, 83, 80, 96, 24, 96]] },
  desert: { name: 'Desert', level: 10, sky: '#FBDDB0', sun: '#E98F55', far: '#E3AC72', near: '#C47E4C', deep: '#74402A', art: [
    ['#3F7356', 44, 22, 58, 22, 58, 100, 44, 100], ['#3F7356', 51, 22, 7], ['#3F7356', 26, 58, 48, 58, 48, 68, 26, 68], ['#3F7356', 21, 42, 31, 42, 31, 63, 21, 63], ['#3F7356', 26, 42, 5], ['#3F7356', 26, 63, 5],
    ['#3F7356', 54, 46, 75, 46, 75, 56, 54, 56], ['#3F7356', 70, 28, 80, 28, 80, 51, 70, 51], ['#3F7356', 75, 28, 5], ['#3F7356', 75, 51, 5], ['#5C9272', 47, 24, 50, 24, 50, 96, 47, 96], ['#E0718C', 51, 14, 5]] },
  snow: { name: 'Snowy peaks', level: 15, sky: '#DCE8F1', sun: '#F8E2B0', far: '#B7CBDC', near: '#86A6C0', deep: '#38566F', art: [
    ['#7C93AB', 62, 34, 112, 104, 16, 104], ['#FFFDF8', 62, 34, 78, 56, 69, 53, 62, 62, 55, 53, 47, 57], ['#5F7890', 26, 8, 78, 104, -26, 104], ['#6E88A1', 26, 8, 30, 104, -26, 104],
    ['#FFFDF8', 26, 8, 43, 39, 34, 35, 27, 46, 18, 35, 9, 39]] },
  city: { name: 'City at night', level: 20, sky: '#2A3564', sun: '#FBE7AE', far: '#46548F', near: '#2F3B70', deep: '#1B2349', isNight: true, art: [
    ['#1B2349', -8, 52, 20, 52, 20, 104, -8, 104], ['#222C59', 22, 14, 50, 14, 50, 104, 22, 104], ['#222C59', 35, 0, 37, 0, 37, 14, 35, 14], ['#1B2349', 52, 38, 80, 38, 80, 104, 52, 104], ['#222C59', 82, 60, 106, 60, 106, 104, 82, 104],
    ...windows(-3, 59, 3, 3, [1, 5]), ...windows(27, 21, 3, 6, [0, 4, 8, 9, 14]), ...windows(57, 45, 3, 4, [2, 3, 7]), ...windows(87, 67, 2, 2, [1])] },
  moon: { name: 'The Moon', level: 25, sky: '#171B30', sun: '#6DAFD4', land: '#8CC29A', far: '#B1B3C0', near: '#838698', deep: '#3D4053', isNight: true, art: [
    ['#C2603A', 34, 62, 18, 88, 34, 84], ['#C2603A', 62, 62, 78, 88, 62, 84], ['#F2C879', 40, 88, 56, 88, 48, 104], ['#FFFDF8', 48, 8, 58, 26, 63, 48, 62, 88, 34, 88, 33, 48, 38, 26], ['#C2603A', 48, 8, 58, 26, 38, 26], ['#2A3564', 48, 48, 9], ['#86C1C0', 48, 48, 6]] },
  mars: { name: 'Mars', level: 30, sky: '#3A1E26', sun: '#F7DDB5', far: '#C9714A', near: '#A24A30', deep: '#5E2A22', isNight: true, art: [
    ['#DADDE6', 60, 26, 64, 26, 64, 62, 60, 62], ['#FFFDF8', 50, 12, 76, 12, 76, 28, 50, 28], ['#2A3564', 69, 20, 5], ['#86C1C0', 69, 20, 3], ['#8D95AB', 20, 48, 23, 48, 23, 64, 20, 64], ['#2A3564', 4, 40, 40, 34, 40, 44, 4, 50],
    ['#FFFDF8', 10, 60, 84, 60, 90, 80, 6, 80], ['#E0AE55', 10, 68, 87, 68, 88, 73, 8, 73], ['#2B2E3F', 18, 88, 12], ['#2B2E3F', 48, 88, 12], ['#2B2E3F', 78, 88, 12], ['#8D95AB', 18, 88, 5], ['#8D95AB', 48, 88, 5], ['#8D95AB', 78, 88, 5]] },
  stars: { name: 'The stars', level: 35, sky: '#16112F', sun: '#F3A6B8', far: '#8E7BC4', near: '#5F4C9C', deep: '#2C2154', isNight: true, art: [
    ['#E0AE55', 50, 42, 30], ['#F2C879', 46, 38, 22], ['#FBE7AE', 40, 31, 9], ['#FFFDF8', -8, 58, -2, 66, 50, 54, 102, 34, 110, 22, 100, 34, 50, 47, 6, 58]] },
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

const KEY = '<rect x="-4" y="-6" width="64" height="12" rx="5" fill="#E0AE55"/><path d="M36 4h9v15h-9zM50 4h9v11h-9z" fill="#E0AE55"/><circle cx="-22" cy="0" r="18.5" fill="none" stroke="#F2C879" stroke-width="13"/>'
const MOON = '<svg viewBox="0 0 250 160" height="140" style="margin:16px auto" aria-hidden="true"><path d="M15 140A110 110 0 0 1 235 140" stroke="#4A7A5F" stroke-width="10" fill="none" stroke-linecap="round"/><circle cx="15" cy="140" r="13" fill="#F2C879"/><circle cx="235" cy="140" r="13" fill="#F2C879"/><path d="M118 66a34 34 0 1 0 38 46a30 30 0 0 1-38-46z" fill="#F2C879"/><g fill="#F2ECDF"><circle cx="74" cy="84" r="2.5"/><circle cx="182" cy="76" r="2.5"/><circle cx="168" cy="124" r="2.5"/></g></svg>'
const BELL = '<svg viewBox="0 0 170 170" height="150" style="margin:18px auto" aria-hidden="true"><circle cx="85" cy="92" r="58" fill="#FFFDF8" stroke="#2F5D46" stroke-width="9"/><path d="M85 60v34l22 14" stroke="#2F5D46" stroke-width="8" fill="none" stroke-linecap="round" stroke-linejoin="round"/><path d="M22 52a34 34 0 0 1 30-28M148 52a34 34 0 0 0-30-28" stroke="#F2C879" stroke-width="11" fill="none" stroke-linecap="round"/></svg>'

const coin = `<svg class="coin" viewBox="0 0 100 100" aria-hidden="true">${picture(COIN)}</svg>`

/// The path from the hills to the stars. Drawn 360 wide, with 96 for every level.
const TRAIL = { end: 40, step: 96, x: t => 180 + 78 * Math.sin(t * 1.15), top: 100, y: t => 100 + (40 - t + .5) * 96 }
const nested = (svg, x, y, w, more = '') => svg.replace('<svg ', `<svg x="${x}" y="${y}" width="${w}" height="${w * 280 / 240}" ${more} `)
function trail(level, costume) {
  const { end, step, x, y } = TRAIL, height = TRAIL.top + end * step, all = Object.entries(PLACES)
  const line = to => 'M' + Array.from({ length: Math.round((to - .4) * 12) + 1 }, (_, i) => { const t = Math.min(to, .4 + i / 12); return `${x(t).toFixed(1)} ${y(t).toFixed(1)}` }).join('L')
  const lands = all.map(([, p], i) => {
    const top = i === 7 ? -50 : y(i * 5 + 5) - 44, low = i ? y(i * 5) - 44 : height
    const edge = i === 7 ? '' : `Q90 ${top - 34} 180 ${top}T360 ${top}`
    const at = i * 5 + 2.5, side = x(at) > 180 ? 14 : 276
    return { i, svg: `<path d="M0 ${top}${edge || 'H360'}V${low + 60}H0z" fill="${i >= 5 ? p.deep : p.far}"/>${p.isNight ? STARS.map(([a, b], k) => `<circle cx="${a * 360}" cy="${top + 70 + b * 1000}" r="${k % 2 ? 1.6 : 2.6}" fill="#FBE7AE"/>`).join('') : ''}
      <g transform="translate(${side} ${y(at) - 35}) scale(.7)">${picture(i ? p.art : VISITORS[0].art)}</g>` }
  }).reverse().map(l => l.svg).join('')
  const stops = Array.from({ length: end }, (_, k) => {
    const n = k + 1, isIn = n <= level, X = x(n), Y = y(n), left = X > 180, dark = n > 20
    const title = TITLES.find(t => t.level === n), gate = all.find(([, p]) => p.level === n && n > 1), rank = n > 1 && Object.values(RANKS).find(k => k.level === n), chest = hasChest(n)
    const words = [gate?.[1].name, title?.name, rank && rank.name + ' costumes', chest && levelCoins(n) + ' coins'].filter(Boolean)
    const label = `<g font-family="inherit" fill="${dark ? '#FFFDF8' : INK}" text-anchor="${left ? 'end' : 'start'}" opacity="${isIn ? 1 : .75}">${words.map((w, i) => `<text x="${X + (left ? -44 : 44)}" y="${Y + 5 + (i - (words.length - 1) / 2) * 21}" font-size="${Math.min(16, ((left ? X : 360 - X) - 54) / w.length * 1.85).toFixed(1)}" font-weight="600">${w}</text>`).join('')}</g>`
    const stone = `<ellipse cx="${X}" cy="${Y + 5}" rx="25" ry="20" fill="${INK}" opacity=".16"/><ellipse cx="${X}" cy="${Y}" rx="25" ry="20" fill="${isIn ? '#F2C879' : '#FFFDF8'}"/>${title ? `<ellipse cx="${X}" cy="${Y}" rx="29" ry="24" fill="none" stroke="${{ bronze: '#A9652F', silver: '#8D95AB', gold: '#C98F22', diamond: '#8FB9D9' }[title.metal]}" stroke-width="5"/>` : ''}`
    const thing = n === level ? '' : chest ? `<g transform="translate(${X - 25} ${Y - 40}) scale(.5)" opacity="${isIn ? 1 : .7}">${picture(CHEST)}</g>`
      : gate ? `<g transform="translate(${X - 4} ${Y}) scale(.42)" opacity="${isIn ? 1 : .8}"><rect x="-4" y="-6" width="64" height="12" rx="5" fill="#A87A28"/><path d="M36 4h9v15h-9zM50 4h9v11h-9z" fill="#A87A28"/><circle cx="-22" r="18.5" fill="none" stroke="#A87A28" stroke-width="13"/></g>`
      : `<text x="${X}" y="${Y + 6}" font-size="17" font-weight="600" text-anchor="middle" fill="${INK}">${n}</text>`
    const small = words.length || n < 2 ? '' : `<g opacity="${isIn ? 1 : .6}"><g transform="translate(${X + (left ? -84 : 40)} ${Y - 9}) scale(.18)">${picture(COIN)}</g><text x="${X + (left ? -62 : 62)}" y="${Y + 5.5}" font-size="15" fill="${dark ? '#FFFDF8' : INK}">${levelCoins(n)}</text></g>`
    return stone + thing + label + small
  }).reverse().join('')
  return `<svg class="trail" viewBox="0 0 360 ${height}" role="img" aria-label="The path. You are on level ${level}"><g>${lands}</g>
    <path d="${line(end)}" fill="none" stroke="#FFFDF8" stroke-opacity=".5" stroke-width="15" stroke-linecap="round" stroke-dasharray="1 24"/><path id="walked" d="" fill="none" stroke="#FFFDF8" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>${stops}
    <g id="walker">${nested(knox('yes', { costume }), -33, -71, 66)}</g></svg>`
}
