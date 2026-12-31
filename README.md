<div align="center">

<a href="https://malfallah.github.io/Knock/"><img src="docs/art/hero.svg" width="100%" alt="Knock. Your apps have a door now. Knox, a friendly keyhole, gets a golden key."></a>

<br><br>

<a href="https://malfallah.github.io/Knock/"><img src="docs/art/button-try.svg" height="54" alt="Try it in your browser"></a>&nbsp;&nbsp;<a href="docs/INSTALL.md"><img src="docs/art/button-install.svg" height="54" alt="Put it on your iPhone"></a>

<br>

![iOS 27](https://img.shields.io/badge/iOS-27-2F5D46?style=flat-square)
![Swift 6](https://img.shields.io/badge/Swift-6-2F5D46?style=flat-square)
![On-device AI](https://img.shields.io/badge/AI-on--device-2F5D46?style=flat-square)
![No tracking](https://img.shields.io/badge/tracking-none-2F5D46?style=flat-square)
[![Build](https://img.shields.io/github/actions/workflow/status/malfallah/Knock/build.yml?style=flat-square&label=build&color=2F5D46)](https://github.com/malfallah/Knock/actions/workflows/build.yml)

</div>

<br>

Most app blockers say no. **Knox asks why.**

You get free time every day, and nobody bothers you while it lasts. When it is used up, your apps have a door, and behind it sits a gatekeeper who listens, thinks and decides.

<br>

<a href="https://malfallah.github.io/Knock/demo/"><img src="docs/art/demo.webp" width="100%" alt="Someone knocks three times and writes: Just bored. Knox says: Boredom passes on its own. Then they write: Reply to my sister about dinner. Knox says: Reply, then come back. A key turns, and the door opens for a few minutes."></a>

<br><br>

## A day with Knock

<img src="docs/art/day.webp" width="100%" alt="Four screens from morning to night: 2 hours of free time, the talk with Knox, a sun that sets while a pass runs, and Knox asleep at bedtime.">

|  |  |
|:--|:--|
| **Free time** | 2 hours a day for all your chosen apps together, or what you set. |
| **Passes** | Then 3 passes of up to 10 minutes. Knox picks the length that fits your reason. |
| **A rest** | 15 minutes between two passes. |
| **Emergency** | One pass of 5 minutes a day, no questions asked. |
| **Bedtime** | Everything closes, even with free time left. |

<br>

## You really knock

Three knocks with your knuckle on the screen, and Knox opens the talk. The touch and the motion sensor feel it together, so a soft tap or a walk does not count. Knock learns how strong you knock, and there is always a button for those who prefer to tap.

<br>

## Meet Knox

<img src="docs/art/moods.svg" width="100%" alt="Knox listens, reads, thinks, says yes, says not now, doubts and sleeps.">

Knox has a face for every moment, and calls you by your name. Prefer someone else at the door? Pick **Future Self**, **Porter**, **Coach** or **Olive**, or make up your own.

<br>

<img src="docs/art/truth.webp" width="100%" alt="Knox knows what it saw. Two screens: That sounds like a lie, with the reason. And: That's not true. You said 5 minutes, I saw 52 minutes today.">

Knox speaks up only when the numbers clearly differ. If the records have a gap, you are believed. And a mere doubt never closes the door on its own.

<br>

<img src="docs/art/week.webp" width="100%" alt="Good weeks take you places. A path through the lands with costumes on the way, and a wardrobe with a ninja, a pirate, a superhero and more.">

Less screen time earns more: half the time brings double the experience. The path leads through 40 levels to the stars, with coins and keys to new places behind the door. Every challenge and every level brings coins for Knox's 20 costumes, and the rare ones take high levels. Finish the path and you have earned the whole wardrobe, down to the last coin. Every tenth level is a title in bronze, silver, gold or diamond. None of it ever buys more time.

<br><br>

## Made to fit you

<img src="docs/art/yours.webp" width="100%" alt="Four screens: your name and your gatekeeper, free time, bedtime, and all settings on one screen.">

One question on each screen, and everything together at the end. Later, a stricter choice counts at once. A looser one waits until tomorrow, so a weak moment cannot undo a good plan.

<br>

## Private by design

- **It thinks on your phone.** The model that comes with iOS reads your reasons, also in flight mode.
- **It talks to nobody.** No account, no server, no tracking.
- **It costs nothing.** A free Apple ID is enough.

<br>

## Get it

You need an iPhone with iOS 27. Without Apple Intelligence, Knox decides by simple rules. **[The guide](docs/INSTALL.md)** takes you through it, with a picture for every step.

**[Download Knock.ipa](https://github.com/malfallah/Knock/releases/latest/download/Knock.ipa)**, right on your iPhone.

New to sideloading? **SideStore** is the way we recommend. You need a computer only for its first setup. **[How to set up SideStore](https://docs.sidestore.io/docs/installation/prerequisites)**

> [!NOTE]
> Knock is a door, not a wall. It is not in the App Store: you install it yourself and refresh it every 7 days. Three automations in Shortcuts bring it to the front, and you can switch them off.

<br>

## What's missing

Apple's **Screen Time API** would make a stronger lock: it can really block an app. It needs a paid Apple developer account, so Knock uses Shortcuts instead, which is free.

Want to help change that? Knock is open to **support, funding, maintainers and new features**. [Open an issue](https://github.com/malfallah/Knock/issues) and say hi.

<br>

## Under the hood

```mermaid
flowchart LR
    A([You open an app]) --> B{Free time left?}
    B -- yes --> C([Go ahead])
    B -- no --> D[Knock comes to the front]
    D -- 3 knocks --> E[You say what for]
    E --> F[The model on your phone reads it]
    F --> G[The rules check it against the day]
    G -- yes --> H([The key turns])
    G -- no --> I([Not now])
    I -- try again --> E
```

The model only gives an opinion. The rules always have the last word, so no clever sentence gets more than the day allows.

| Part | What is inside |
|:--|:--|
| [`Core`](Core) | Every rule, as a Swift package without a screen. Tested one by one, and with thousands of random events. |
| [`App`](App) | SwiftUI, App Intents, AlarmKit and Foundation Models. Nothing from third parties but the font. |
| [`UITests`](UITests) | A walk through every screen on a simulator. The screenshots above come from there. |
| [`site`](site) | The website and its demo, in plain HTML, CSS and JavaScript. The demo plays every situation, and answers with the same rules as the app. |
| [`server`](server) | The AI behind the demo, because a website can't use the one of an iPhone. It runs at Cloudflare and stores nothing. The app never talks to it. |

```bash
swift test --package-path Core
```

[How it works, in detail](docs/PLAN.md)

<br>

<div align="center">
<img src="App/Assets.xcassets/AppIcon.appiconset/icon.png" width="72" alt="The Knock icon">

<sub>Knock is a personal project. It is not connected to Apple or to any of the apps it guards.<br>The font is Outfit, under the <a href="App/Fonts/OFL.txt">Open Font License</a>.</sub>
</div>
