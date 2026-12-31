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
3. **Emergency.** One pass of 5 minutes a day, without a talk, also at night. That
   day earns nothing in a challenge.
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
- It is a real chat. The model gets every message on its own side, the facts it cannot know by
  itself (time, date, app, passes left) and what the rules decided, and answers freely. It may talk
  about anything, and leads back to what the person needs. `Voice.swift` makes sure that its words
  never promise what was not decided. The plain sentences are only for without a model.
- Only talking, like a hello or a question about anything, is answered. It is not one of the two questions and never
  gets a no. Who names nothing, or admits to be bored, is never doubted.
- Only the records say what was asked before, not the model. A no does not count.
- If the model claims a repeat, simple rules decide. Only an idle
  wish gets a no before all questions were asked.
- Only a yes ends the talk. After a no, the person can try to persuade Knox. Something they did
  before, a plan for when they stop, and a real point count (`Argument`). Two of them win up to
  5 minutes, one of them gets a question for the other. Begging, orders and tricks never count.
- Facts like the time are written by the app, and the model only says them. A question of the model
  has to ask for what is missing, or the plain one takes its place.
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

## Challenges

A challenge lasts seven days: less time than usual, fewer passes, or calm evenings.
What it asks for depends on the free time. With more than 4 hours there is more to give up:
30% less instead of 20%, no pass instead of one, 2 quiet hours instead of one.

- A day is good if the goal was met, everything was left on time, and the emergency pass was
  not used. A lost day earns nothing, and the week goes on.
- **Experience** for a good day is 2400 divided by the minutes that are allowed, from 5 to 40.
  Half the screen time earns double. The last day of a perfect week counts four times.
- Every 100 are a **level**. Levels are stops on a path that leads from the hills to the stars, 40 in all.
- Every fifth level is a **key** to the gate of the next place.
- **Coins** come from levels (20 up to level 10, then 40, 60 and 80, five times as many
  from the chest on every level that ends in 3 or 8, and 500 at the end), 4,000 in all, and from experience:
  one for five, 780 by the end of the path. Together that is 4,780, the price of the whole wardrobe, so
  whoever finishes the path can buy everything and has no coin left, whatever challenges it took. After
  that no more coins come, only levels. Each challenge has a second one that asks for more and brings
  half as much experience again. The app never calls anything hard or easy, it only shows what all
  seven days bring.
- One challenge a week, chosen from three that change every week.
- Whoever opens an app that would break it, or reaches its limit inside one, meets Knox first. It can
  still be left, after seeing what is lost and ten seconds of waiting. What was earned stays, and the
  next challenge waits until the seven days would be over. An emergency pass only costs the day.
- Every fifth level Knox asks for 15 minutes less free time a day, for 100 XP, down to half an hour.
- Coins buy **costumes** for Knox, and nothing else. There are 20 in five ranks: common (80 coins),
  rare (180, from level 10), epic (250, level 20), legendary (320, level 30) and mythic (950,
  level 40). Nothing here ever gives more time.
- Every tenth level is a **title** with a badge on the first screen and a celebration: bronze
  (Time Tamer), silver (Guardian of Time), gold (Master of Time) and diamond (Legend of Time).
- Costumes and places are chosen in the wardrobe. A card with the costume, the title and the
  level can be sent to a friend as a picture.
- Each of the first three perfect weeks brings a visitor that stays in the sky.

Test versions can have **demo controls** on the first screen, which arrange a situation around the real
time (`DemoScene.swift`). The real progress is put aside in a file and comes back with one tap. The
flag `TESTVERSION` puts them in (see `project.yml`). It is off, and an official release is refused with them.

There is no server, so levels are compared by sending them to a friend.
The pictures are lists of shapes in `site/demo/drawings.js`. `node docs/art/pictures.js`
writes them into the app. Trees of earlier versions became experience.

## Building

There is no Mac involved. GitHub builds the app, checks it, and walks through it on
a simulator. `swift test --package-path Core` runs the rules anywhere.
