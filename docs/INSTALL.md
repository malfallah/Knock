# Put Knock on your iPhone

You need an iPhone with Apple Intelligence, iOS 27, and a free Apple ID.

## 1. Install

1. Sign in to GitHub and open the
   [latest finished build](https://github.com/malfallah/Knock/actions/workflows/build.yml?query=is%3Asuccess).
   Download **Knock-ipa** at the bottom of the page and unzip it.
2. Install `Knock.ipa` with SideStore, AltStore or Sideloadly.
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

iPhone does not let a free app block other apps. Two automations in **Shortcuts**
do it instead. Knock shows these steps too, and ticks them off once they work.

### When an app opens

1. In Shortcuts, open **Automation**, tap **+**, then **App**.
2. Pick your apps. Choose **Is Opened** only, and turn **Is Closed** off.
3. Choose **Run Immediately**. Tap **Next**.
4. Add the action **Check the Gate**, then the action **Guard Until the Pass Ends**.
5. In both, tap **App** and choose **Shortcut Input**. This hands over the name of
   the app that was opened.

### When an app closes

1. Make a second automation: **+**, **App**, the same apps.
2. Choose **Is Closed** only, and turn **Is Opened** off. Choose **Run Immediately**.
3. Add the action **Record Leaving**, with **App** set to **Shortcut Input**.

If an action shows **Open When Run**, turn it off. Knock comes to the front by
itself when it has to.

### Try it

Open one of the apps, close it, and go back to Knock. Both lines should have a
tick. If Knock says that an automation is set up wrong, the closing one also runs
on opening: turn its **Is Opened** off.

## 4. Check it on your phone

These things can only be seen on a real iPhone.

- [ ] **Free time runs out:** set the free time to 15 minutes and use them up.
      Knock should come to the front. If not, the alarm rings 5 seconds later. Set
      the free time back **on the same day**. From tomorrow, it only grows by 15
      minutes a week.
- [ ] **A pass ends:** the same should happen after a pass.
- [ ] **Locked phone:** lock the phone inside an app for a few minutes. The free
      time should not go down.
- [ ] **Your knock:** in **Settings > Knock**, knock 3 times with your knuckle. Then
      try it on the first screen when your free time is used up. If soft taps count
      too, or knocks do not, teach it again. Thick cases make knocks weaker.
- [ ] **The gatekeeper:** turn on airplane mode, then **Settings > Check-up >
      Test the gatekeeper**. It tries 40 reasons and shows its score, and how many
      honest reasons it doubted.

**Settings > Check-up** also has a log of what happened. **Share log** sends it.

## If the gate is not reliable

Replace **Check the Gate** with these actions, and leave the guard after them:

1. **Is the Gate Closed**, with App set to Shortcut Input
2. **If** the answer is true
3. **Open App**: Knock
4. **End If**

## What it cannot do

- You can switch the automations off or delete the app. No free app can prevent
  that.
- If iPhone does not let Knock come to the front when time is up, the alarm is
  all there is.
- Without the closing automation, Knock cannot know that you left. It then counts
  too much, and tells you so on its first screen.
