# Install and set up

There are two apps. They look and work the same. The difference is what stops
you.

| | **Time Coach** | **Coach + Foqos** |
|---|---|---|
| File | `TimeCoach.ipa` | `TimeCoachFoqos.ipa` |
| Needs | Nothing else | [Foqos](https://apps.apple.com/app/id6736793117), free on the App Store |
| Without a pass | The coach comes to the front | Apple's block screen covers the app |
| When time is up | The coach comes to the front, or an alarm rings | Foqos blocks the app again, or an alarm rings |
| If everything of ours fails | The app stays open | Foqos blocks by itself after 50 minutes a day |
| Setup | 2 automations | 1 Foqos profile, 2 shortcuts, 2 automations |

**Start with Coach + Foqos if you want a real block.** Install only one of them:
a free Apple ID allows three sideloaded apps, and two gates would get in each
other's way. Foqos comes from the App Store, so it does not count.

## 1. Install

1. Sign in to GitHub, open the
   [latest green build](https://github.com/malfallah/Screen-Time-Coach/actions/workflows/build.yml?query=is%3Asuccess),
   download **TimeCoach-ipa** or **TimeCoachFoqos-ipa** at the bottom of the
   page, and unzip it.
2. Install the `.ipa` the way you installed the test app. Time Coach replaces the
   test app. Coach + Foqos is a separate app, so delete the test app first.
3. **Do not put it inside LiveContainer.** Shortcuts would not see its actions,
   and the way back from Shortcuts would not work.
4. It has to be refreshed every 7 days. The app reminds you a day before. Your
   tree stays.

Then open the app. Its **Set up once** screen shows the steps below in short.

## 2. Allow alarms and choose your apps

Tap **Allow** under "Allow alarms and notifications" and accept both questions.
Without this, nothing rings when your time is up.

Tap **Choose apps** in the coach. You can pick any app, also one that is not in
the list. iPhone does not let a free app read or change the choice you make in
Shortcuts or Foqos, so choose the same apps there. If you forget one here, it
is added the first time it is opened.

A sideloaded app like YouTube works too, if it is installed as a real app. Apps
inside LiveContainer do not.

## 3. Only for Coach + Foqos: Foqos and two shortcuts

**In Foqos**, allow Screen Time, then make one profile:

| Setting | Value |
|---|---|
| Apps | The same apps |
| How it starts | Manual |
| Schedule | Every day, 6:30 AM to 6:25 AM |
| Allow Timed Breaks | On, 50 minutes |
| Allow Multiple Breaks | On |
| Prevent App Deletion | On |
| Prevent New App Installs | **Off**, or the coach cannot be refreshed |

The 50 minutes are only a safety net: 30 a day, 5 for the emergency pass, and 15
that Apple needs to end a break after midnight. The coach keeps to 30. The
schedule starts the next morning, so start the profile by hand for today.

Foqos needs a short gap between two days, so it does not block from 6:25 to 6:30
AM. The coach still guards the gate then. Foqos also ends every break at
midnight; tap **Open** in the coach if that cuts an emergency pass short.

**In Shortcuts**, make two shortcuts with exactly these names:

| Name | Its only action |
|---|---|
| `Time Coach Unlock` | Foqos: **Start Foqos Break** |
| `Time Coach Lock` | Foqos: **End Foqos Break** |

The first time each one runs, iPhone may ask for permission. Choose Always Allow.
Turn off **Show When Run** in both actions if you see it, and in End Foqos Break
in the automation below, so that no message waits for a tap.

## 4. Two automations

In **Shortcuts > Automation**, tap +, then **App**. Choose your apps and **Run
Immediately** for both. Turn off "Notify When Run" if you see it.

**Is Opened**, with these actions in this order:

| Time Coach | Coach + Foqos |
|---|---|
| 1. Check the Gate | 1. Check the Gate |
| 2. Guard Until the Pass Ends | 2. Guard Until the Pass Ends |
| | 3. End Foqos Break |
| | 4. Confirm the Lock |

**Is Closed**, with one action: Record Leaving.

Set **App** to **Shortcut Input** in Check the Gate, Guard and Record Leaving.
If the check-up later shows "App with no name", make one automation for each app
and type its name there.

## 5. Try it

Tap **Done** in the coach first.

Do this once. **Rules > Setup > Check-up** shows what happened, and "Share log"
sends all of it. These points can only be seen on a real iPhone.

- [ ] **Gate:** open a gated app without a pass, 5 times. The coach should come
      to the front each time. If iPhone asks something first, or it fails, use
      the backup below.
- [ ] **Talk:** check in with "just bored", then with a real reason.
- [ ] **Same reason:** use the same reason again later, in other words. The
      gatekeeper should notice.
- [ ] **Offline:** turn on airplane mode and tap **Test the gatekeeper**. It
      tries 40 reasons. Send me the score and the wrong answers.
- [ ] **Time is up:** stay in the app past the end of a pass. The coach should
      come to the front (Time Coach) or the app should be blocked (Coach +
      Foqos). If not, the alarm rings 5 seconds later.
- [ ] **The alarm:** tap Leave. The coach should open. If it does not, note that.
- [ ] **Control Center:** open it and lock the phone during a pass. Does the
      check-up say "closed"?
- [ ] **Only Coach + Foqos:** open a gated app without a pass. You should see the
      block screen. Then check in: Shortcuts shows for a moment, the coach comes
      back, and the app opens.

### If the gate is not reliable

Replace Check the Gate in the "Is Opened" automation with these actions, and
leave the others after them:

1. **Is the Gate Closed**, App: Shortcut Input
2. **If** the answer is true
3. **Open App**: the coach
4. **End If**

## What it cannot do

- You can always turn off the automations, stop the profile in Foqos, or delete
  the app. No free app can prevent that. For more protection, let someone else
  set a Screen Time passcode, or use Foqos's own password or hard mode for the
  profile. We have not tried hard mode together with breaks.
- Time Coach on its own does not block. If iPhone does not let it come to the
  front at the end of a pass, the alarm is all there is.
- Without the "Is Closed" automation, the tree cannot know that you stayed too
  long.
