# How Knock works

## The day

1. **Free time.** All chosen apps share it: 2 hours, or what was set. Knox counts
   and stays away. A notice comes 5 minutes before the end, and Knock when it is up.
   It tries four times within a minute, because a notification does not always start the automation.
   (Locking the phone usually closes the app too. If iOS does not report that, the
   time goes on, but nothing rings on a locked phone.)
2. **Passes.** When it is used up, the gate closes. There are 3 passes of up to 10
   minutes, with 15 minutes between them. Knox picks the length. The notice comes 1 minute
   before the end.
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
| `App/Intents/` | The actions that Shortcuts runs when an app opens or closes, or when Knock sends a notification. |
| `App/Gatekeeper/` | Asks the model on the phone (Foundation Models) for a decision. |
| `App/Screens/` | The screens and drawings, in SwiftUI. |
| `App/EndSignal.swift` | The notice, the notification that brings Knock to the front, and the alarm behind it (AlarmKit). |
| `UITests/` | A walk through every screen on a simulator. |
| `site/` | The website and the demo. |

## Knocking

A knock touches the screen and jolts the phone at the same moment. `KnockDetector`
in `Core` counts only what does both: a touch, and within a tenth of a second a sudden
change in the motion sensor. Three knocks, with no pause longer than 1.2 seconds, open
the talk. The setup learns from three knocks: the first knock must have 65% of the
weakest later, and the next two a little less, so firm touches do not start it.

The sensor runs only while the gate is open and the first screen is shown. It needs no
permission. A button does the same, also for VoiceOver.

## Who decides

The model reads the reason and suggests an answer. The rules have the last word:

- After two questions it must decide.
- A pass is never longer than the rules allow. It is 5 minutes at most if a pass
  was used today for nearly the same reason, if someone stayed too long, or if something was
  untrue.
- Only the records say what was asked before, not the model. A no does not count.
- If the model claims a repeat, simple rules decide. Only an idle
  wish gets a no before all questions were asked, and a no never has a question.
- Only a yes ends the talk. After a no, the person can try to persuade Knox.
- Without the model, or when it cannot answer, simple rules decide.

## Truth

Some sentences are claims: "first time today", "I didn't use it yet", "only 10
minutes", "I left on time". The model may miss them, so the words are read as well.
`FactCheck.swift` then compares it with what was recorded. It speaks up only
if the words really say so and the numbers clearly differ. If an app came in without
a name, or a closing was never reported, the records are not complete, and it stays quiet.

If something merely sounds wrong, the model has to say why. It can do that once in a
talk, and a doubt alone never closes the door.

Something untrue never opens the door in the same answer. The person can always try
again with the real reason.

## Building

There is no Mac involved. GitHub builds the app, checks it, and walks through it on
a simulator. `swift test --package-path Core` runs the rules anywhere.
