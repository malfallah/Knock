'use strict'
// Draws the pictures that show how to make the automations in Shortcuts.
// The app and the guide use the same files. Run: node docs/art/setup.js
const { chromium } = require('playwright')
const fs = require('fs'), path = require('path')
const root = path.join(__dirname, '../..'), assets = path.join(root, 'App/Assets.xcassets')
const data = (file, type) => `data:${type};base64,${fs.readFileSync(path.join(root, file)).toString('base64')}`
const icon = `<img class="icon" src="${data('App/Assets.xcassets/AppIcon.appiconset/icon.png', 'image/png')}">`
const style = `<style>
@font-face{font-family:O;src:url(${data('App/Fonts/Outfit-Regular.ttf', 'font/ttf')})}@font-face{font-family:O;font-weight:600;src:url(${data('App/Fonts/Outfit-SemiBold.ttf', 'font/ttf')})}
*{box-sizing:border-box}body{margin:0;font:15px/1.3 O;color:#fff}
#p{position:relative;width:320px;height:290px;background:#000;overflow:hidden;padding:12px}
.bar{display:flex;justify-content:center;align-items:center;gap:7px;height:34px;margin-bottom:9px;position:relative;font-weight:600;font-size:16px}.bar .icon{width:22px;height:22px}
.back{position:absolute;left:0;width:34px;height:34px;border-radius:17px;background:#1c1c1e;display:grid;place-items:center;font-size:22px;line-height:1;padding-bottom:3px}
.block{background:#2c2c2e;border-radius:19px;margin-bottom:9px;overflow:hidden}.words{padding:9px 13px;line-height:28px}
.pill{background:#263645;color:#4a94f7;border-radius:7px;padding:3px 7px;white-space:nowrap}.pale{color:#4a6f9c}.app{display:inline-block;width:15px;height:15px;border-radius:4px;vertical-align:-2px;margin-right:5px}
.icon{width:21px;height:21px;border-radius:5px;vertical-align:-5px;margin-right:4px}.sign{color:#9a9a9f;margin-right:4px}.arrow{display:inline-grid;place-items:center;width:18px;height:18px;border:1.5px solid #4a94f7;border-radius:9px;color:#4a94f7;font-size:11px;line-height:1;vertical-align:1px;margin-left:4px}
.line{display:flex;justify-content:space-between;align-items:center;border-top:1px solid #48484a;padding:0 13px;height:36px}.switch{width:46px;height:24px;border-radius:12px;background:#5b5b60;padding:2px}.switch::after{content:'';display:block;width:27px;height:20px;border-radius:10px;background:#fff}.switch.on{background:#65cf6a}.switch.on::after{margin-left:15px}
.search{display:flex;align-items:center;gap:8px;background:#333335;border-radius:20px;height:38px;padding:0 13px;color:#9a9a9f}.token{background:#a5a5ab;color:#fff;border-radius:4px;padding:2px 7px}.search b{font-weight:400;color:#fff}
.item{display:flex;align-items:center;gap:12px;background:#363638;border-radius:19px;padding:9px 14px;margin-bottom:9px;font-weight:600}.item small{display:block;font-weight:400;font-size:12.5px;color:#a0a0a5}.item .icon{width:26px;height:26px;margin:0}.item>span:first-child{width:24px;text-align:center;font-size:18px}
h2{font-size:19px;margin:4px 6px 9px;font-weight:600}
.sheet{position:absolute;left:12px;right:12px;bottom:12px;background:#1f1f21;border-radius:28px;padding:14px;box-shadow:0 0 0 1px #3a3a3c}.tools{display:flex;justify-content:space-around;margin-top:12px;color:#8e8e93;font-size:19px;line-height:1}
.ring{outline:3.5px solid #F2B441;outline-offset:3px;position:relative}.ring[data-n]::after{content:attr(data-n);position:absolute;right:-11px;top:-14px;width:22px;height:22px;border-radius:11px;background:#F2B441;color:#1F2A22;font:600 13px/22px O;text-align:center}
.keys{position:absolute;left:0;right:0;bottom:0;background:#1c1c1e;padding:11px 6px 9px}.sug{display:flex;justify-content:center;margin-bottom:12px}.sug span{background:#3a3a3c;color:#4a94f7;border-radius:9px;padding:6px 12px}
.k{display:flex;gap:5px;justify-content:center;margin-top:7px}.k span{width:26px;height:27px;border-radius:5px;background:#48484a;display:grid;place-items:center;font-size:14px}
</style>`
// Drawn after screenshots of Shortcuts on iOS 27.
const lens = '<svg width="17" height="17" viewBox="0 0 20 20" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"><circle cx="8" cy="8" r="6"/><path d="M13 13l5 5"/></svg>'
const bar = title => `<div class="bar"><span class="back">‹</span>${title}</div>`
const pill = (text, more = '') => `<span class="pill" ${more}>${text}</span>`
const app = (name, color) => pill(`<span class="app" style="background:${color}"></span>${name}`)
const toggle = (name, isOn, isRinged) => `<div class="line">${name}<span ${isRinged ? `class="ring" data-n="${isRinged}" style="border-radius:12px"` : ''}><span class="switch ${isOn ? 'on' : ''}" style="display:block"></span></span></div>`
const INPUT = '⤓ Shortcut Input'
const when = (is, rings) => `<span class="sign">⧉</span>When ${app('Instagram', '#d6409f')} or ${app('YouTube', '#e5342b')} <span class="pill ${rings ? 'ring' : ''}" ${rings ? 'data-n="1" style="margin-right:9px"' : ''}>+</span> is <span class="pill ${rings ? 'ring' : ''}" ${rings ? 'data-n="2" style="margin-left:5px"' : ''}>${is}</span>`
const actions = {
  opened: value => [`Check the gate for ${value}`],
  closed: value => [`Record leaving ${value}`],
  notice: () => ['Check the Time'],
}
const names = { opened: ['Check the Gate'], closed: ['Record Leaving'], notice: ['Check the Time'] }
const titled = is => is === 'opened' ? 'Opened' : 'Closed'

const bell = '<svg width="17" height="18" viewBox="0 0 20 21" fill="#b5b5ba" style="vertical-align:-3px;margin-right:6px"><path d="M3 15c2-2 1-5 2-8a5 5 0 0 1 6-4 4 4 0 0 0 4 6c0 3 0 4 2 6z"/><circle cx="15" cy="5" r="3"/><path d="M7 17h6a3 3 0 0 1-6 0z"/></svg>'
const notice = isRinged => `${bell}When I receive a notification from <span class="pill ${isRinged ? 'ring' : ''}" ${isRinged ? 'data-n="1" style="margin-right:9px"' : ''}>${icon}Knock</span> <span class="pill">+</span>`
const trigger = is => `${bar('New Shortcut')}<div class="block"><div class="words" style="line-height:34px;padding:11px 13px 13px">${is === 'notice' ? notice(true) : when(titled(is), true)}<span class="arrow" style="margin-left:14px">⌄</span></div>${toggle('Automation', true, is === 'notice' ? 2 : 3)}${toggle('Notify', false)}</div>`
const find = is => `<div class="search" style="margin-bottom:22px">${lens}<b>Knock</b></div>${names[is].map(name => `<div class="item ring" style="margin-bottom:19px;padding:13px 14px">${icon}${name}</div>`).join('')}`
const input = is => `<div class="block" style="margin-top:14px"><div class="words" style="line-height:34px">${icon}${actions[is](`<span class="pill pale ring" style="margin-left:4px">App</span>`)[0]}</div></div>
  <div class="keys"><div class="sug"><span class="ring">${INPUT}</span></div>${['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'].map(keys => `<div class="k">${[...keys].map(k => `<span>${k}</span>`).join('')}</div>`).join('')}</div>`
const done = is => `<div class="block"><div class="words">${is === 'notice' ? notice() : when(titled(is), false)}<span class="arrow">›</span></div></div>
  ${actions[is](pill(INPUT)).map(text => `<div class="block"><div class="words">${icon}${text}${is === 'opened' ? '<span class="arrow">⌄</span>' : ''}</div>${is === 'closed' ? '' : '<div class="line">Open When Run<span class="switch on"></span></div>'}</div>`).join('')}`

const pictures = {
  'setup-plus': `${bar('New Shortcut')}<div class="sheet"><div class="search ring" style="height:42px">${lens}Search</div><div class="tools"><span>↶</span><span>↷</span><span>ⓘ</span><span>⇪</span><span style="color:#fff">▶</span></div></div>`,
  'setup-app': `<div class="search" style="margin-bottom:12px">${lens}<span class="token">Automation</span></div><div class="item" style="margin-bottom:8px"><span style="color:#4a94f7">⌨</span><div>Keyboard<small>“When my keyboard is connected”</small></div></div>
    <h2>Apps</h2><div class="item ring" style="margin-bottom:14px"><span style="color:#b5b5ba">⧉</span><div>App<small>“When Weather is opened or closed”</small></div></div><div class="item"><span style="color:#4a94f7">▤</span><div>Wallet<small>“When I tap a Wallet Card or Pass”</small></div></div>`,
  'setup-when-opened': trigger('opened'), 'setup-when-closed': trigger('closed'),
  'setup-notice': `<div class="search" style="margin-bottom:14px">${lens}<span class="token">Automation</span></div><div class="item ring" style="margin-top:20px"><span>${bell}</span><div>Notification<small>“When I receive a notification”</small></div></div>`,
  'setup-when-notice': trigger('notice'), 'setup-find-notice': find('notice'), 'setup-done-notice': done('notice'),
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
