# How Knock works

## The day

1. **Free time.** All chosen apps share it: 3 hours, or what was set. Knox counts
   and stays away. A locked phone does not count. (If iOS ends the guard while the
   phone is locked, the alarm still comes, and at most 15 minutes are counted.)
2. **Passes.** When it is used up, the gate closes. There are 3 passes of up to 10
   minutes, with 15 minutes between them. Knox picks the length.
3. **Emergency.** One pass of 5 minutes a day, without a talk, also at night. The
   tree does not grow that day.
4. **Bedtime.** Everything is closed, with or without free time left. The new day
   starts when it ends.

Choices that make things easier are slow. More free time starts tomorrow, 15
minutes at most, once a week. A new bedtime starts tomorrow. Less free time counts
at once, and can be taken back on the same day.

## The parts

| Part | What it does |
|---|---|
| `Core/` | The rules as plain Swift, without any screen. Every call is told the time, so everything can be tested. |
| `App/Intents/` | The actions that Shortcuts runs when an app opens or closes. |
| `App/Gatekeeper/` | Asks the model on the phone (Foundation Models) for a decision. |
| `App/Screens/` | The screens and drawings, in SwiftUI. |
| `App/EndSignal.swift` | The alarm at the end (AlarmKit), or a notification. |
| `UITests/` | A walk through every screen on a simulator. |
| `site/` | The website and the demo. |

## Knocking

A knock touches the screen and jolts the phone at the same moment. `KnockDetector`
in `Core` counts only what does both: a touch, and within a tenth of a second a sudden
change in the motion sensor. Three knocks, with no pause longer than 1.2 seconds, open
the talk. The setup learns from three knocks: half of the weakest is enough later.

The sensor runs only while the gate is open and the first screen is shown. It needs no
permission. A button does the same, also for VoiceOver.

## Who decides

The model reads the reason and suggests an answer. The rules have the last word:

- After two questions it must decide.
- A pass is never longer than the rules allow. It is 5 minutes at most if the
  reason was used today already, if someone stayed too long, or if something was
  untrue.
- Without the model, or when it cannot answer, simple rules decide.

## Truth

The model only points at a claim: "first time today", "only 10 minutes", "I left on
time". `FactCheck.swift` then compares it with what was recorded. It speaks up only
if the words really say so and the numbers clearly differ. If an app came in without
a name, or a closing was never reported, the records are not complete, and it stays quiet.

If something merely sounds wrong, the model has to say why. It can do that once in a
talk, and a doubt alone never closes the door.

Something untrue never opens the door in the same answer. The person can always try
again with the real reason.

## Building

There is no Mac involved. GitHub builds the app, checks it, and walks through it on
a simulator. `swift test --package-path Core` runs the rules anywhere.
