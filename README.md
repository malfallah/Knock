<div align="center">

<img src="App/Assets.xcassets/AppIcon.appiconset/icon.png" width="120" alt="The Knock icon: hills and a sun seen through a keyhole">

# Knock

**Your apps have a door now.**

You get free time every day. When it is used up, Knox asks what you want inside, and decides.

[![Build](https://github.com/malfallah/Screen-Time-Coach/actions/workflows/build.yml/badge.svg)](https://github.com/malfallah/Screen-Time-Coach/actions/workflows/build.yml)

### [Try it in your browser](https://malfallah.github.io/Screen-Time-Coach/) · [Put it on an iPhone](docs/INSTALL.md)

</div>

| Free time | Knock | Go in | Good night |
|:-:|:-:|:-:|:-:|
| ![Hills seen through a keyhole, with the free time left](docs/screens/home-free.jpg) | ![Knox asks: What for, Sam?](docs/screens/knock.jpg) | ![The sun sets while a pass runs](docs/screens/pass.jpg) | ![Knox asleep at bedtime](docs/screens/bedtime.jpg) |

## What it does

**Free time first.** 3 hours a day for all your chosen apps together, or what you set. No questions, no pop-ups.

**Then a gatekeeper.** Say in your own words why you want in. Knox asks back if it is vague, picks a length that fits, or says no. You get 3 passes of up to 10 minutes, with 15 minutes between them, and one emergency pass.

**It knows what it saw.** "It's my first time today" is compared with your real visits. Knox speaks up only when the numbers clearly differ. If something just sounds off, it tells you why and lets you answer.

**The sun sets.** While you are inside, the sun goes down. When it is gone, Knock comes back, and an alarm rings if you stay.

**Good night.** At bedtime everything closes, even with free time left.

**A tree grows** for every day you keep your limits. Miss a day and it waits. It never dies.

| A yes | A doubt | An untruth | Your tree |
|:-:|:-:|:-:|:-:|
| ![Go on, Sam. 6 minutes.](docs/screens/yes.jpg) | ![That sounds like a lie, Sam.](docs/screens/doubt.jpg) | ![You said 5 minutes, I saw 52 minutes](docs/screens/untrue.jpg) | ![4 of 7 days kept](docs/screens/tree.jpg) |

## Yours to set

| Names | Free time | Bedtime | Settings |
|:-:|:-:|:-:|:-:|
| ![Your name and the name of the gatekeeper](docs/screens/names.jpg) | ![3 hours of free time](docs/screens/time.jpg) | ![When do you sleep?](docs/screens/night.jpg) | ![All settings](docs/screens/settings.jpg) |

Setup asks one thing on each screen and shows everything together at the end. Later, less free time counts at once (and can be undone the same day), but more starts tomorrow, 15 minutes at a time, once a week. That keeps a weak moment from undoing a good plan.

## Private, and free

- The model that comes with iOS reads your reasons, on the phone and offline.
- No account, no server, no tracking. The app talks to nobody.
- No paid developer account. It works with a free Apple ID.

## What to know first

- It is not in the App Store. You install it yourself and refresh it every 7 days.
- It needs iOS 27 and an iPhone with Apple Intelligence.
- It is a door, not a wall. Two automations in Shortcuts bring it to the front, and you can switch them off. Apple keeps real blocking for paid developer accounts.

## How it is built

SwiftUI, App Intents, AlarmKit and Foundation Models, with no other dependencies. The rules live in [`Core`](Core), a Swift package without any screen, with tests for every rule. GitHub builds the app and walks through every screen on a simulator; the pictures above come from there.

```bash
swift test --package-path Core
```

More in [how it works](docs/PLAN.md). The website and its demo are in [`site`](site). The demo has the same screens and sounds, but answers with simple rules instead of the model.

<sub>Knock is a personal project and is not connected to Apple or to any of the apps it guards. The font is Outfit, under the [Open Font License](App/Fonts/OFL.txt).</sub>
