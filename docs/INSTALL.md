# Put Knock on your iPhone

You need an iPhone with iOS 27 and a free Apple ID. Knox is at its best with Apple
Intelligence. Without it, Knox decides by simple rules: it knows words, but not
what they mean, so it is easier to fool.

## 1. Install

1. Download [Knock.ipa](https://github.com/malfallah/Knock/releases/download/v2.0-test2/Knock.ipa), right on your iPhone.
   This is a test version, 2.0 follows soon.
2. Install `Knock.ipa` with **SideStore**, the way we recommend.
   [How to set up SideStore](https://docs.sidestore.io/docs/installation/prerequisites). You need a computer only the first time.
   AltStore and Sideloadly work too.
3. **Do not put it inside LiveContainer.** Shortcuts would not see its actions.
4. A free Apple ID signs apps for 7 days. Knock reminds you a day before. Your
   tree and your settings stay.

**Coming from Time Coach?** Knock replaces it. Your apps, trees and automations
stay. If you used the version with Foqos, stop its profile in Foqos, then delete
that app, its two shortcuts and its automations.

## 2. Go through the setup

Open Knock. It asks one thing on each screen: names, your knock, apps, free
time, bedtime, alarm and door. At the end you see all choices together and can change any of
them.

## 3. Hang the door

iPhone does not let a free app block other apps. Three automations in
**Shortcuts** do it instead. Knock shows these steps too, and ticks them off once they work.

The pictures are drawings. Names and places can differ a little on your iPhone.
Tap where you see a golden ring.

### When an app opens

<table>
<tr>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-plus.imageset/setup-plus.png" width="100%" alt=""><br><b>1.</b> In Shortcuts, make a new shortcut with the plus sign. Tap Search and choose Automation.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-app.imageset/setup-app.png" width="100%" alt=""><br><b>2.</b> Under Apps, choose App.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-when-opened.imageset/setup-when-opened.png" width="100%" alt=""><br><b>3.</b> Add your apps with the plus sign. Choose Opened. Turn Automation on, and Notify off.</td>
</tr>
<tr>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-find-opened.imageset/setup-find-opened.png" width="100%" alt=""><br><b>4.</b> Tap Search again and type Knock. Add Check the Gate.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-input-opened.imageset/setup-input-opened.png" width="100%" alt=""><br><b>5.</b> If App is empty, tap it and choose Shortcut Input.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-done-opened.imageset/setup-done-opened.png" width="100%" alt=""><br><b>6.</b> It should look like this, with all your apps. Leave Open When Run on.</td>
</tr>
</table>

### When an app closes

<table>
<tr>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-plus.imageset/setup-plus.png" width="100%" alt=""><br><b>1.</b> Now a second shortcut. Tap Search and choose Automation.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-app.imageset/setup-app.png" width="100%" alt=""><br><b>2.</b> Under Apps, choose App.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-when-closed.imageset/setup-when-closed.png" width="100%" alt=""><br><b>3.</b> Add the same apps. Choose Closed. Turn Automation on, and Notify off.</td>
</tr>
<tr>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-find-closed.imageset/setup-find-closed.png" width="100%" alt=""><br><b>4.</b> Tap Search again and type Knock. Add Record Leaving.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-input-closed.imageset/setup-input-closed.png" width="100%" alt=""><br><b>5.</b> If App is empty, tap it and choose Shortcut Input.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-done-closed.imageset/setup-done-closed.png" width="100%" alt=""><br><b>6.</b> It should look like this, with all your apps.</td>
</tr>
</table>

### When your time is up

<table>
<tr>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-plus.imageset/setup-plus.png" width="100%" alt=""><br><b>1.</b> A third shortcut. Tap Search and choose Automation.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-notice.imageset/setup-notice.png" width="100%" alt=""><br><b>2.</b> Choose Notification.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-when-notice.imageset/setup-when-notice.png" width="100%" alt=""><br><b>3.</b> Tap App and choose Knock. Turn Automation on, and Notify off. It needs no filter.</td>
</tr>
<tr>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-find-notice.imageset/setup-find-notice.png" width="100%" alt=""><br><b>4.</b> Tap Search again and type Knock. Add Check the Time.</td>
<td width="33%" valign="top"><img src="../App/Assets.xcassets/setup-done-notice.imageset/setup-done-notice.png" width="100%" alt=""><br><b>5.</b> It should look like this. Leave Open When Run on.</td>
</tr>
</table>

**A dashed line around the first block?** Then the automation is off, and Shortcuts
says above it what is missing.

**Leave Open When Run on.** Knock still opens only when it has to. With it off,
iPhone may not let Knock come to the front.

**Did you use the version with the guard?** Remove **Guard Until the Pass Ends**
from your opening automation, and add the third one above. The guard does nothing
any more, so its counter is gone too.

### Try it

1. Open one of the apps, close it, and go back to Knock. The first two lines should
   have a tick.
2. Open the third line, tap **Send a test** and go to the Home Screen. After the
   notification came, the third line should have a tick too.

If Knock says that an automation is set up wrong, the closing one also runs on
opening: choose **Closed** only.

## 4. Check it on your phone

These things can only be seen on a real iPhone.

- [ ] **Free time runs out:** set the free time to 15 minutes and use them up.
      A notice comes 5 minutes before the end. Then Knock should come to the
      front. If not, the alarm rings 5 seconds later. Set
      the free time back **on the same day**. From tomorrow, it only grows by 15
      minutes a week.
- [ ] **A pass ends:** the same should happen, with a notice 1 minute before.
- [ ] **Locked phone:** lock the phone inside an app and look into the log of the
      check-up later. It should say that the app was closed.
- [ ] **Your knock:** in **Settings > Knock**, knock 3 times with your knuckle. Then
      try it on the first screen when your free time is used up. The first
      knock must be nearly as strong as the ones you taught it, the next two may be
      softer. If touches count too, or knocks
      do not, teach it again. Thick cases make knocks weaker.
- [ ] **The gatekeeper:** turn on airplane mode, then **Settings > Check-up >
      Test the gatekeeper**. It tries 40 reasons and shows its score, and how many
      honest reasons it doubted.

**Settings > Check-up** also has a log of what happened. **Share log** sends it.

## If the gate is not reliable

Replace **Check the Gate** with these actions:

1. **Is the Gate Closed**, with App set to Shortcut Input
2. **If** the answer is true
3. **Open App**: Knock
4. **End If**

## What it cannot do

- You can switch the automations off or delete the app. No free app can prevent
  that.
- If iPhone does not let Knock come to the front when time is up, the alarm is
  all there is.
- If iPhone does not report that an app was closed when you lock the phone inside
  it, the free time goes on counting.
- Without the closing automation, Knock cannot know that you left. It then counts
  too much, and tells you so on its first screen.
