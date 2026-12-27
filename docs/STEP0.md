# Step 0: try it on the iPhone

This test app answers one question: does the free way work on your phone? It is
not the real design yet.

## 1. Install

1. Sign in to GitHub on your computer, open the
   [latest green build](https://github.com/malfallah/Screen-Time-Coach/actions/workflows/build.yml?query=is%3Asuccess),
   and download **ScreenTimeCoach-ipa** at the bottom of the page. Unzip it to
   get `ScreenTimeCoach.ipa`.
2. Install it with a free Apple ID. These tools ask for your Apple ID, so
   consider making a separate one just for this.
   - **Windows:** [Sideloadly](https://sideloadly.io). Connect the phone by
     cable, drop in the `.ipa`, and start.
   - **Linux:** [iloader](https://github.com/nab138/iloader). Install `usbmuxd`,
     connect the phone by cable, and use its option to import any IPA. You do
     not need SideStore for this test.
3. On the iPhone, trust your Apple ID in Settings > General > VPN & Device
   Management. Turn on Settings > Privacy & Security > Developer Mode.
   Do both before opening the app.
4. Open **Time Coach** and allow notifications. Write down the "Data kept
   since" date.

If a tool says it does not support your iOS version, stop there and note which
tool and version. That is a result too.

### Already using SideStore or LiveContainer?

- **Install Time Coach as a real app, not inside LiveContainer.** iPhone does not
  see apps inside LiveContainer as separate apps, so we expect its actions to be
  missing in Shortcuts. The AI test can still be tried there.
- For the same reason, a gated app must be a real app too.
- A free Apple ID allows three sideloaded apps. LiveContainer counts as one.
- "No valid pairing file": make a new one on the computer with
  [idevice_pair](https://github.com/jkcoxson/idevice_pair), choose only **Remote
  pairing**, and pick that file in SideStore.

## 2. Make the automations

In **Shortcuts > Automation**, make two for Instagram. Choose **Run
Immediately** for both.

| When | Action |
|---|---|
| App > Instagram > **Is Opened** | Time Coach: **Check the Gate**, App: `Instagram` |
| App > Instagram > **Is Closed** | Time Coach: **Record Leaving**, App: `Instagram` |

## 3. Test

Every result appears in the app under "What happened". "Share the list" sends
all of it.

- [ ] **Gate:** tap "Set back to 0". Open Instagram 20 times and count yourself,
      starting with 3 tries. If iPhone asks you anything, stop and use the backup
      below. An automation that never runs cannot be counted by the app. Swipe
      Time Coach away before some tries, and restart the phone once.
- [ ] **Flash:** record the screen once. How long is Instagram visible?
- [ ] **Pass:** start a 2 minute pass. Instagram should open and stay open.
- [ ] **End of pass:** stay past the end. The notification should appear. Close
      Instagram and check that the list says how late you were.
- [ ] **Lock and Control Center:** during a pass, lock and unlock inside
      Instagram, then open Control Center. Does the list say "closed"?
- [ ] **AI:** turn on airplane mode, turn off Wi-Fi, and tap "Test 6 reasons".
- [ ] **One for several apps:** add TikTok and YouTube to the "Is Opened"
      automation, and use **Shortcut Input** as the App. The list shows what
      Shortcuts sent.
- [ ] **After 7 days:** install again over the old app, with the same tool and
      the same Apple ID. Do not delete the app first. The "Data kept since" date
      must be the same.

## If the gate is not reliable

Try the backup before giving up. Set the counts back to 0, and use these actions
in the "Is Opened" automation instead of Check the Gate:

1. Time Coach: **Is the Gate Closed**, App: `Instagram`
2. **If** the answer is true
3. **Open App**: Time Coach
4. **End If**
