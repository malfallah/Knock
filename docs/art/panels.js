'use strict'
// Puts the screenshots of the walkthrough (docs/screens) on wide panels for the
// README, and records the demo. Run after site/build.sh: node docs/art/panels.js
const { chromium } = require('playwright')
const fs = require('fs'), os = require('os'), path = require('path'), http = require('http'), { execFileSync } = require('child_process')
const root = path.join(__dirname, '../..'), site = path.join(root, 'build/site')
const data = (file, type) => `data:${type};base64,${fs.readFileSync(path.join(root, file)).toString('base64')}`
const shot = name => `<div class="phone"><img src="${data(`docs/screens/${name}.jpg`, 'image/jpeg')}"></div>`
const style = `<style>
@font-face{font-family:O;src:url(${data('App/Fonts/Outfit-Regular.ttf', 'font/ttf')})}@font-face{font-family:O;font-weight:600;src:url(${data('App/Fonts/Outfit-SemiBold.ttf', 'font/ttf')})}
*{box-sizing:border-box}body{margin:0;font:22px/1.4 O;color:#1F2A22;background:transparent}
.panel{position:relative;width:1280px;height:740px;border-radius:36px;overflow:hidden}
.panel>svg{position:absolute;inset:0;width:100%;height:100%}
.phone{position:absolute;border:9px solid #111A14;border-radius:46px;overflow:hidden;box-shadow:0 26px 60px #0a140f59;background:#F2ECDF}.phone img,.phone iframe{display:block;width:100%;height:100%;border:0}
.words{position:absolute;left:76px;width:480px}h2{font-size:58px;line-height:1.06;margin:0;font-weight:600;letter-spacing:-.5px}.words p{margin:22px 0 0;font-size:25px;color:#46513F}
.light{color:#F2ECDF}.light p{color:#CBD8C0}
.cap{position:absolute;text-align:center;font-weight:600;font-size:25px}.cap small{display:block;font-weight:400;font-size:18px}
</style>`
const put = (name, x, y, w, turn = 0) => shot(name).replace('class="phone"', `class="phone" style="left:${x}px;top:${y}px;width:${w}px;height:${Math.round((w - 18) * 2.166 + 18)}px;transform:rotate(${turn}deg)"`)
const hills = (sky, sun, far, near) => `<svg viewBox="0 0 1280 740" preserveAspectRatio="xMidYMid slice"><rect width="1280" height="740" fill="${sky}"/>${sun}<path d="M0 500Q320 390 660 470T1280 430V740H0z" fill="${far}"/><path d="M0 620Q380 520 760 600T1280 580V740H0z" fill="${near}"/></svg>`
const caption = (x, title, text, light) => `<div class="cap ${light ? 'light' : ''}" style="left:${x}px;top:46px;width:264px">${title}<small>${text}</small></div>`

const panels = {
  // From morning to night, over one landscape.
  day: `<svg viewBox="0 0 1280 740"><defs><linearGradient id="s"><stop stop-color="#FBE9C6"/><stop offset=".42" stop-color="#F7DDA9"/><stop offset=".66" stop-color="#E9A873"/><stop offset=".84" stop-color="#3B5547"/><stop offset="1" stop-color="#16291F"/></linearGradient>
    <linearGradient id="f"><stop stop-color="#9DB98E"/><stop offset=".6" stop-color="#86A47A"/><stop offset="1" stop-color="#214735"/></linearGradient><linearGradient id="n"><stop stop-color="#5F8A63"/><stop offset=".6" stop-color="#4C7355"/><stop offset="1" stop-color="#0E1C15"/></linearGradient></defs>
    <rect width="1280" height="740" fill="url(#s)"/><path d="M0 470Q320 380 660 450T1280 410V740H0z" fill="url(#f)"/><path d="M0 620Q380 530 760 600T1280 570V740H0z" fill="url(#n)"/><g fill="#F2ECDF"><circle cx="1010" cy="30" r="2.5"/><circle cx="1246" cy="60" r="2.5"/><circle cx="1262" cy="190" r="2"/><circle cx="960" cy="22" r="2"/></g></svg>
    ${caption(47, 'Free time', 'No questions asked')}${caption(354, 'Knock', 'Say what for')}${caption(661, 'Go in', 'Until the sun sets')}${caption(968, 'Good night', 'The door is shut', 1)}
    ${put('home-free', 54, 136, 250)}${put('knock', 361, 136, 250)}${put('pass', 668, 136, 250)}${put('bedtime', 975, 136, 250)}`,
  truth: `<svg viewBox="0 0 1280 740"><rect width="1280" height="740" fill="#2F5D46"/><circle cx="1010" cy="360" r="400" fill="#386B52"/></svg>
    <div class="words light" style="top:210px"><h2>Knox knows what it saw.</h2><p>What you say is compared with what really happened. If something only sounds off, Knox says why, and you can answer.</p></div>${put('doubt', 632, 78, 276, -4)}${put('untrue', 926, 62, 290, 3)}`,
  week: `${hills('#FBE9C6', '<circle cx="560" cy="120" r="62" fill="#F2C879"/>', '#9DB98E', '#5F8A63')}
    <div class="words" style="top:150px"><h2>Good weeks take you places.</h2><p>Pick a challenge. Good days bring levels and keys, and keys open what is behind the door.</p></div>${put('challenge', 632, 62, 290, -3)}${put('places', 934, 78, 276, 4)}`,
  yours: `<svg viewBox="0 0 1280 740"><rect width="1280" height="740" fill="#CBD8C0"/><circle cx="640" cy="900" r="560" fill="#BCCDB0"/></svg>
    ${caption(47, 'Names', 'Yours, and the keeper’s')}${caption(354, 'Free time', '15 minutes to 8 hours')}${caption(661, 'Bedtime', 'Any night you like')}${caption(968, 'Everything', 'On one screen')}
    ${put('names', 54, 136, 250)}${put('time', 361, 136, 250)}${put('night', 668, 136, 250)}${put('settings', 975, 136, 250)}`,
}

async function main() {
  const only = process.argv[2]
  const browser = await chromium.launch()
  const webp = (from, to, options) => execFileSync('ffmpeg', ['-y', '-loglevel', 'error', ...from, ...options, path.join(__dirname, to)])
  const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'art-'))
  if (only !== 'demo') {
    const page = await browser.newPage({ viewport: { width: 1280, height: 740 }, deviceScaleFactor: 2 })
    for (const [name, html] of Object.entries(panels)) {
      await page.setContent(style + `<div class="panel">${html}</div>`)
      await page.evaluate(() => document.fonts.ready)
      await page.screenshot({ path: `${temp}/${name}.png`, omitBackground: true })
      webp(['-i', `${temp}/${name}.png`], name + '.webp', ['-c:v', 'libwebp', '-quality', '86'])
    }
  }
  if (only !== 'panels') await record(browser, temp, webp)
  await browser.close()
}

/// Knocks twice, gets a no and a yes, and goes in.
async function record(browser, temp, webp) {
  const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.jpg': 'image/jpeg', '.ttf': 'font/ttf', '.wav': 'audio/wav' }
  const server = http.createServer((ask, answer) => {
    const file = path.join(site, path.normalize(ask.url.split('?')[0]).replace(/\/$/, '/index.html'))
    fs.readFile(file, (error, body) => { answer.writeHead(error ? 404 : 200, { 'content-type': types[path.extname(file)] || 'text/plain' }); answer.end(body) })
  }).listen(0)
  const page = await browser.newPage({ viewport: { width: 960, height: 640 } })
  const base = `http://localhost:${server.address().port}`
  await page.goto(base)
  await page.setContent(`<base href="${base}/">` + style + `<div class="panel" style="width:960px;height:640px;border-radius:0">${hills('#FBE9C6', '<circle cx="640" cy="130" r="66" fill="#F2C879"/>', '#9DB98E', '#5F8A63')}
    <div class="words" style="top:150px;left:56px;width:440px"><h2 style="font-size:54px">Knock 3 times.<br>Say what for.</h2><p>Knox listens and decides, on your phone, offline.</p></div><div class="phone" style="left:600px;top:22px;width:288px;height:597px"><iframe style="width:390px;height:836px;transform:scale(.693);transform-origin:0 0" src="demo/?start=used"></iframe></div></div>`)
  const phone = page.frameLocator('iframe'), frame = () => page.frames()[1]
  await phone.getByText('3 passes left').waitFor()
  await frame().addStyleTag({ content: '#demo{display:none!important}' })
  await page.waitForTimeout(800)
  const shots = []
  let isOn = true
  const camera = (async () => { while (isOn) { const at = Date.now(); const file = `${temp}/f${shots.length}.png`; await page.screenshot({ path: file }); shots.push([file, at]); await new Promise(next => setTimeout(next, Math.max(0, 66 - (Date.now() - at)))) } })()
  const rest = ms => page.waitForTimeout(ms)
  const say = async words => { await phone.locator('#say').pressSequentially(words, { delay: 45 }); await rest(250); await phone.locator('#say').press('Enter') }
  const knock = async () => { for (let i = 0; i < 3; i++) { await phone.locator('.rap').click(); await rest(230) } await phone.locator('#say').waitFor() }
  await rest(900)
  await knock(); await rest(900)
  await say('Just bored'); await phone.getByText('Boredom passes').waitFor(); await rest(1900)
  await phone.getByRole('button', { name: 'Close' }).click(); await rest(500)
  await knock(); await rest(700)
  await say('Reply to my sister about dinner'); await phone.getByText('Reply, then come back').waitFor(); await rest(1500)
  await phone.getByRole('button', { name: 'Open the door' }).click(); await phone.getByText('4 minutes left').waitFor(); await rest(2000)
  isOn = false; await camera; server.close()
  const list = shots.map(([file, at], i) => `file '${file}'\nduration ${(((shots[i + 1]?.[1] ?? at + 80) - at) / 1000).toFixed(3)}`).join('\n')
  fs.writeFileSync(`${temp}/list.txt`, list)
  console.log(shots.length, 'frames,', (shots.at(-1)[1] - shots[0][1]) / 1000, 's')
  webp(['-f', 'concat', '-safe', '0', '-i', `${temp}/list.txt`], 'demo.webp', ['-vf', 'fps=15', '-c:v', 'libwebp_anim', '-quality', '72', '-loop', '0'])
}
main().catch(error => { console.error(error); process.exit(1) })
