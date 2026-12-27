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
| Blocking | Apple Shortcuts automations. No Foqos, no Family Controls |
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
| Emergency pass | 1 a day, 5 minutes, works at bedtime |
| New day starts | 6:30 AM |
| Gated apps | Instagram, TikTok, YouTube |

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
6. A notification arrives when the pass ends.
7. A second automation runs when the app **is closed**, so we know if you
   stayed past the end.

### What it cannot do

- It cannot close an app you are already in. The notification, and the tree not
  growing, are the pressure to leave.
- It cannot stop you turning off the automations or deleting the app. Optional
  help: block app deletion in Apple's Screen Time, with a passcode someone else
  sets.
- Bedtime is only a gate. Optional help: turn on Apple's Downtime for the same
  hours to get a real system block.

## The gatekeeper

- Each check in is a new AI session. It gets the strict instructions, minutes
  and passes left, the time, the conversation so far, and **today's memory**.
- It must answer in a fixed shape: `decision` (ask, deny, allow), `minutes`,
  `repeated` (yes or no), and `reply` (at most two short sentences).
- Code then clamps `minutes` to what the rules allow, and turns a third `ask`
  into a deny.
- If no pass is possible (none left, still waiting, bedtime), the AI is not
  asked. The app says no and shows when to come back.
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
  caught by code.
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

Swift and SwiftUI, one app target with no extensions, so it needs only one of
the free account's limited app slots and no App Groups.

```
project.yml            XcodeGen project, so no Mac is needed to edit it
Core/                  Swift package, no Apple UI: rules, passes, days, tree
Core/Tests/            unit tests
App/Intents/           GateIntent (opened), LeaveIntent (closed)
App/Gatekeeper/        AI session, instructions, fallback
App/Screens/           one file per screen
App/Art/               door, sky, tree
.github/workflows/     test, build, upload the unsigned .ipa
```

Data is saved as one JSON file on the phone.

## Steps

Each step ends with something to install and check.

### 0. Prove it works (do this before anything else)

A tiny app with one screen and both intents. Go on only if these pass:

- [ ] GitHub Actions builds an unsigned `.ipa` with the Xcode 27 runner
- [ ] It installs from Windows or Linux with a free Apple ID on this iOS version
- [ ] Opening Instagram brings our app to the front, 20 times out of 20, without
      iPhone asking anything. Include tries after swiping our app away and after
      restarting the phone
- [ ] With a pass running, Instagram opens and stays open
- [ ] The "is closed" automation runs and records the time
- [ ] What "is closed" does when the phone is locked, or Control Center is opened,
      inside the app. The tree depends on this number, so step 2 must not trust
      a single close event
- [ ] The on-device AI answers in airplane mode
- [ ] Given a short list of earlier reasons, the AI spots a reworded repeat
- [ ] One automation can cover several apps, or we need one per app
- [ ] The app can be refreshed after 7 days without losing data

**If installing fails:** try another sideloading tool, and if none support this
iOS version, wait or use the paid account.
**If opening is unreliable:** stop and reconsider the paid account ($99 a year),
which allows real blocking.

### 1. Rules
`Core` with tests: daily minutes, passes, waits, bedtime across midnight, day
change, clock or time zone changes, emergency pass.

### 2. Gate and passes
Home, Pass running, Bedtime and Rules screens, notifications, saving.

### 3. Gatekeeper
Check in screen with light chat, the AI and same-day memory, plus a list of
about 40 test reasons (good, weak, repeated, reworded, and attempts to trick it)
to tune the instructions.

### 4. Tree
Plant, Tree, Grove, and the nightly growth.

### 5. Finish
Setup screen, animations, app icon, accessibility, and an install guide.

## Main risks

| Risk | Plan |
|---|---|
| Sideloading tools lag behind new iOS versions | Tested in step 0; keep the `.ipa` tool-independent |
| Free installs expire every 7 days | Refresh with the sideloading tool; reminder on day 6 |
| Gated app flashes before the gate appears | Judged from a screen recording in step 0; cannot be fully removed |
| The AI misses a reworded repeat | Tested in step 0; the wait and daily limits still apply |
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
- Step 0: built and reviewed. Next: try it on the iPhone, see `docs/STEP0.md`.

## Still to confirm

1. Windows or Linux, for the install guide
2. Whether the app can be installed next to the two other sideloaded apps (a
   free Apple ID allows three)
