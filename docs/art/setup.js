'use strict'
// Draws the pictures that show how to make the two automations in Shortcuts.
// The app and the guide use the same files. Run: node docs/art/setup.js
const { chromium } = require('playwright')
const fs = require('fs'), path = require('path')
const root = path.join(__dirname, '../..'), assets = path.join(root, 'App/Assets.xcassets')
const data = (file, type) => `data:${type};base64,${fs.readFileSync(path.join(root, file)).toString('base64')}`
const icon = `<img class="icon" src="${data('App/Assets.xcassets/AppIcon.appiconset/icon.png', 'image/png')}">`
const style = `<style>
@font-face{font-family:O;src:url(${data('App/Fonts/Outfit-Regular.ttf', 'font/ttf')})}@font-face{font-family:O;font-weight:600;src:url(${data('App/Fonts/Outfit-SemiBold.ttf', 'font/ttf')})}
*{box-sizing:border-box}body{margin:0;font:15px/1.3 O;color:#1c1c1e}
#p{position:relative;width:320px;height:290px;background:#F2F2F7;overflow:hidden;padding:14px 16px}
.bar{display:flex;justify-content:space-between;align-items:center;height:34px;margin-bottom:10px}.bar b{font-size:16px}
h1{font-size:26px;margin:0 0 10px;font-weight:600}.blue{color:#0a7aff}.grey{color:#8e8e93}
.card{background:#fff;border-radius:14px;padding:0 14px;margin-bottom:10px}.row{display:flex;align-items:center;gap:10px;min-height:44px;border-top:1px solid #e5e5ea}.row:first-child{border:0}.row i{margin-left:auto;font-style:normal}
.box{display:grid;place-items:center;width:28px;height:28px;border-radius:7px;color:#fff;font-weight:600;flex:none}.icon{width:28px;height:28px;border-radius:7px;flex:none}
.plus{display:grid;place-items:center;width:32px;height:32px;border-radius:16px;background:#fff;color:#0a7aff;font-size:25px;line-height:1}
.ring{outline:4px solid #E5A93B;outline-offset:3px;position:relative}.ring[data-n]::after{content:attr(data-n);position:absolute;right:-13px;top:-15px;width:24px;height:24px;border-radius:12px;background:#E5A93B;color:#1F2A22;font:600 14px/24px O;text-align:center}
.tabs{position:absolute;left:16px;right:16px;bottom:14px;height:54px;border-radius:27px;background:#fff;display:flex;justify-content:space-around;align-items:center;font-size:12px;text-align:center;box-shadow:0 2px 12px #0001}.tabs span{padding:5px 12px;border-radius:20px}.tabs svg{display:block;margin:0 auto 1px}
.on{display:inline-grid;place-items:center;width:22px;height:22px;border-radius:11px;background:#0a7aff;color:#fff;font-size:13px}.off{display:inline-block;width:22px;height:22px;border-radius:11px;border:2px solid #c7c7cc}
.pill{background:#dcebff;color:#0a7aff;border-radius:7px;padding:2px 8px;white-space:nowrap}.pale{background:#eef0f3;color:#8e9db5}
.act{display:flex;gap:10px;align-items:center;background:#fff;border-radius:14px;padding:12px 14px;margin-bottom:10px;line-height:1.75}.input{background:#fff;border-radius:14px;padding:10px 14px;margin-bottom:10px}
.keys{position:absolute;left:0;right:0;bottom:0;background:#d1d4db;padding:9px 6px 8px}.sug{display:flex;gap:8px;justify-content:center;margin-bottom:10px}.sug span{background:#fff;border-radius:9px;padding:6px 12px}
.k{display:flex;gap:5px;justify-content:center;margin-top:7px}.k span{width:26px;height:28px;border-radius:5px;background:#fff;display:grid;place-items:center;font-size:14px}
</style>`
const svg = d => `<svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round">${d}</svg>`
const bar = (left, title, right) => `<div class="bar"><span class="blue">${left}</span><b>${title}</b><span class="blue">${right}</span></div>`
const row = (box, text, end = '', ring = '') => `<div class="row"><span ${ring}>${box}</span><span>${text}</span><i>${end}</i></div>`
const box = (color, sign) => `<span class="box" style="background:${color}">${sign}</span>`
const act = (before, value, after, isSet = true, ring = '') => `<div class="act">${icon}<span>${before} <span class="pill ${isSet ? '' : 'pale'}" ${ring}>${value}</span>${after}</span></div>`
const INPUT = 'Shortcut Input'
const actions = {
  opened: value => [['Check the gate for', value, ''], ['Guard', value, ' until the pass ends']],
  closed: value => [['Record leaving', value, '']],
}
const names = { opened: ['Check the Gate', 'Guard Until the Pass Ends'], closed: ['Record Leaving'] }

const when = is => `<style>.row{min-height:37px}.card{margin-bottom:9px}</style>${bar('Back', 'When', 'Next')}<div class="card">${row('App', '', '<span class="blue">3 apps</span>')}</div>
  <div class="card">${['Opened', 'Closed'].map(name => { const on = name.toLowerCase() === is; return `<div class="row">Is ${name}<i class="${on ? 'ring' : ''}" style="border-radius:11px;height:22px"><span class="${on ? 'on' : 'off'}">${on ? '✓' : ''}</span></i></div>` }).join('')}</div>
  <div class="card"><div class="row">Run After Confirmation<i style="height:22px"><span class="off"></span></i></div><div class="row">Run Immediately<i class="ring" style="border-radius:11px;height:22px"><span class="on">✓</span></i></div></div>`
const find = is => `${bar('Cancel', 'Add Action', '')}<div class="card" style="background:#e3e3e8;border-radius:20px"><div class="row" style="min-height:38px">${svg('<circle cx="8" cy="8" r="5"/><path d="M12 12l5 5"/>')}Knock</div></div>
  <div style="padding-top:6px">${names[is].map((name, i) => `<div class="card ring" ${is === 'opened' ? `data-n="${i + 1}"` : ''} style="margin-bottom:18px"><div class="row">${icon}${name}</div></div>`).join('')}</div>`
const input = is => { const [before, value, after] = actions[is]('App')[0]
  return `${bar('', 'Automation', 'Done')}${act(before, value, after, false, 'style="margin-left:5px;outline:4px solid #E5A93B;outline-offset:3px"')}
  <div class="keys"><div class="sug"><span class="blue ring" style="border-radius:9px">${INPUT}</span></div>${['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'].map(keys => `<div class="k">${[...keys].map(k => `<span>${k}</span>`).join('')}</div>`).join('')}</div>` }
const done = is => `${bar('', 'Automation', `<span class="ring" style="border-radius:8px;padding:2px 6px">Done</span>`)}<div class="input">Receive <span class="pill">App</span> as input</div>${actions[is](INPUT).map(a => act(...a)).join('')}`

const pictures = {
  'setup-plus': `<div class="bar"><span></span><span class="plus ring" data-n="2">+</span></div><h1>Automation</h1><div class="grey">No automations yet</div>
    <div class="tabs"><span>${svg('<path d="M3 6l7-4 7 4-7 4zM3 11l7 4 7-4"/>')}Library</span><span class="blue ring" data-n="1">${svg('<circle cx="10" cy="10" r="8"/><path d="M10 5v5l3 2"/>')}Automation</span><span>${svg('<rect x="3" y="3" width="14" height="14" rx="4"/>')}Gallery</span></div>`,
  'setup-app': `${bar('Cancel', 'New Automation', '')}<div class="card">${row(box('#ff9500', '◷'), 'Time of Day')}${row(box('#5856d6', '◉'), 'Alarm')}</div>
    <div class="card ring">${row(box('#0a7aff', '▢'), 'App')}</div><div class="card">${row(box('#34c759', '✈'), 'Airplane Mode')}${row(box('#0a7aff', '⌔'), 'Wi-Fi')}</div>`,
  'setup-when-opened': when('opened'), 'setup-when-closed': when('closed'),
  'setup-find-opened': find('opened'), 'setup-find-closed': find('closed'),
  'setup-input-opened': input('opened'), 'setup-input-closed': input('closed'),
  'setup-done-opened': done('opened'), 'setup-done-closed': done('closed'),
}

async function main() {
  const browser = await chromium.launch()
  const page = await browser.newPage({ viewport: { width: 320, height: 290 }, deviceScaleFactor: 3 })
  for (const [name, html] of Object.entries(pictures)) {
    await page.setContent(`${style}<div id="p">${html}</div>`)
    await page.evaluate(() => document.fonts.ready)
    const folder = path.join(assets, name + '.imageset')
    fs.mkdirSync(folder, { recursive: true })
    await page.screenshot({ path: path.join(folder, name + '.png') })
    fs.writeFileSync(path.join(folder, 'Contents.json'), JSON.stringify({ images: [{ filename: name + '.png', idiom: 'universal', scale: '3x' }], info: { author: 'xcode', version: 1 } }, null, 2) + '\n')
  }
  await browser.close()
}
main()
