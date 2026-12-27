# Screen Time Coach: build plan

A strict, offline gatekeeper for distracting apps on one iPhone. You open a
gated app, our app steps in, an on-device AI asks why, and you get a short pass
or a no. Keeping your limits grows a tree.


## Decisions

| Topic | Choice |
|---|---|
| Cost | Free: free Apple ID, no server, no paid AI |
| Phone | iPhone 16 Pro, iOS 27.2.1 |
| Language | English |
| Blocking | Two apps from one code base: **Time Coach** (Apple Shortcuts only) and **Coach + Foqos** (the free app Foqos is the lock) |
| AI | Apple's on-device Foundation Models |
| Gatekeeper | One strict personality, no setting |
| Look | Original palette (sand and green), light chat, minimal, animated |
| Not included | Friends, focus timer, points, accounts, analytics |

### Rules (confirmed)

These live in one file, `Rules.swift`. The app shows them but cannot change them.

| Rule | Value |
|---|---|
| Minutes a day | 30 |
| Passes a day | 3 |
| Longest pass | 10 minutes, any length from 1 up |
| Wait between passes | 15 minutes |
| Follow-up questions | 2, then the gatekeeper must decide |
| Bedtime | 10:30 PM to 6:30 AM, every day |
| Emergency pass | 1 a day, 5 minutes. Offered at bedtime, after a no, and when no pass is possible |
| New day starts | 6:30 AM |
| Gated apps | Chosen by you. Starts with Instagram, TikTok, YouTube |

## How it works

1. A Shortcuts automation runs when a gated app **is opened**. It calls our
   `GateIntent`.
2. `GateIntent` checks for a running pass. If there is one, it does nothing.
   If not, it brings our app to the front.
3. **Check in:** you type a reason. The AI asks for more, says no, or offers
   minutes.
4. The rules check the offer. **The rules always win over the AI.**
5. "Open the door" starts the pass and opens the gated app. The automation runs
   again, sees the pass, and stays out of the way.
6. When the pass ends, the second action of the automation (`GuardIntent`)
   brings our app to the front if you are still in the gated app. If iPhone does
   not allow that, an alarm rings 5 seconds later until you answer it, and its
   button opens our app. A notification replaces the alarm if alarms are off.
7. A second automation runs when the app **is closed**, so we know if you
   stayed past the end.

### With Foqos

Foqos may use Apple's real app blocking, which a free Apple ID cannot. Its
profile blocks the chosen apps all day. A pass is a **break** in Foqos.

1. "Open the door" runs the shortcut "Time Coach Unlock" (Start Foqos Break).
   Shortcuts calls back, and only then the pass starts and the app opens. If
   Foqos reports an error, there is no pass and none is used up.
2. When the pass ends, the guard is done and the automation goes on with "End
   Foqos Break". Then `LockedIntent` takes back the alarm. If Foqos fails, the
   alarm rings.
3. Whenever our app comes to the front with the lock open and no pass running,
   it runs "Time Coach Lock" by itself. After a failed try it waits a minute
   and shows a button, so nobody is sent back and forth.
4. Opening a gated app without a pass also ends a break, so a break started by
   hand in Foqos does not help.
5. Foqos allows 50 minutes of breaks a day: 30, 5 for the emergency pass, and 15
   because Apple needs at least that much to end a break after midnight. After that Apple's system blocks by
   itself, whatever happens to our app.

### What it cannot do

- On its own, it cannot close an app. It can only come to the front or ring.
- It cannot stop you turning off the automations or deleting the app. Optional
  help: block app deletion in Apple's Screen Time, with a passcode someone else
  sets.
- On its own, bedtime is only a gate. Optional help: Apple's Downtime for the
  same hours.

## The gatekeeper

- Each check in is a new AI session. It gets the strict instructions, minutes
  and passes left, the time, the conversation so far, and **today's memory**.
- It must answer in a fixed shape: `decision` (ask, deny, allow), `minutes`,
  `repeated` (yes or no), and `reply` (at most two short sentences).
- Code then clamps `minutes` to what the rules allow, and turns a third `ask`
  into a deny.
- If no pass is possible (none left, still waiting, bedtime), the AI is not
  asked. The app says no and shows when to come back.
- If the model refuses to read a reason, that counts as a question, so it is
  never a way to the pass below.
- If the AI is unavailable, the app says so and offers a 60 second wait for a
  pass of up to 5 minutes, within the same rules.
- Nothing you type leaves the phone.

### Same-day memory

The gatekeeper knows what already happened today, so the same excuse does not
work twice.

- After each check in the app saves one short record: time, app, your reason,
  the decision, minutes given, and whether you left on time. The app writes
  this, not the AI, so the facts are always right.
- The next check in includes today's records. If there are many, it sends the
  newest in full and only counts for the older ones, because the on-device
  model can read a limited amount of text.
- **A repeated reason is challenged, not called a lie.** "You replied to Sam at
  2 PM. What's different now?" A clear new detail can earn a shorter pass. No
  new detail means no.
- Asking again after a no needs a new reason. Rewording the old one is a repeat.
- Staying past a pass earlier today makes the next pass shorter.
- Code enforces the important part: a pass for a repeated reason is at most 5
  minutes. The AI marks `repeated` in its answer, and exact repeats are also
  caught by code. A pass that was allowed but never used does not count as asked.
- Memory is wiped at 6:30 AM. It never leaves the phone.

## The tree

- Plant a tree for 7, 14 or 30 days. It grows at the end of each kept day.
- A day is **kept** if you did not stay more than 1 minute past any pass and did
  not use the emergency pass. Being told no does not count against you.
- A missed day means no growth. The tree never shrinks or dies.
- A finished tree moves to the grove with a short burst of bright color.
- Rewards never give extra minutes.

## Screens

Home, Check in, Pass running, Bedtime, Plant, Tree, Grove, Rules, and a one-time
Setup that installs and tests the automations. All animation respects Reduce
Motion.

## Code

Swift and SwiftUI. Two app targets share all code; the flag `FOQOS` picks the
lock. No extensions, so an app needs only one of the free account's limited app
slots and no App Groups.

```
project.yml            XcodeGen project, so no Mac is needed to edit it
Core/                  Swift package, no Apple UI: rules, passes, days, tree
Core/Tests/            unit tests
App/Door.swift         opens and closes the way in, alone or with Foqos
App/EndSignal.swift    the alarm at the end of a pass
App/Intents/           the actions for Shortcuts
App/Gatekeeper/        AI session, instructions, test of 40 reasons
App/Screens/           the screens and drawings
UITests/               a walk through every screen
.github/workflows/     test, build, upload the unsigned .ipa
```

Data is saved as one JSON file on the phone.

## Main risks

| Risk | Plan |
|---|---|
| Sideloading tools lag behind new iOS versions | Works on iOS 27.2.1; keep the `.ipa` tool-independent |
| Free installs expire every 7 days | Refresh with the sideloading tool; reminder on day 6 |
| Gated app flashes before the gate appears | Cannot be fully removed alone. With Foqos the app is covered |
| The AI misses a reworded repeat | Test of 40 reasons in the app; the wait and daily limits still apply |
| The AI is talked into a pass | Rules cap the damage at 3 passes and 30 minutes a day |
| Private repository build minutes run out | Test `Core` on Linux; use Mac builds only when needed |

## Checking the work

Every step is checked before it is handed over:

1. Unit tests and a clean build with no warnings on GitHub Actions.
2. A **new, independent subagent** reviews the code against this plan and looks
   for bugs. It gets the plan and the code, not the author's reasoning.
3. Every real finding is fixed, then the tests and the review run again.
4. What only an iPhone can show is listed as a short checklist for the owner,
   and never reported as working before it was tried.

## Status

- Design and rules: approved.
- On the phone, the test app showed: free install, both automations, passes and
  the signal at the end work.
- Both full apps are built. What only a phone can show is the list in
  `docs/INSTALL.md`, step 5.
