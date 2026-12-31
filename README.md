<p align="center">
  <img src="docs/icon.png" width="128" alt="a little apple holding a glass bar">
</p>

<h1 align="center">trackbar</h1>

<p align="center">your macbook trackpad is a touch bar now. and you can feel the buttons.</p>

![the bars](docs/bars.png)

Rest a finger on the top edge of your trackpad and a Touch Bar opens at the bottom of the screen, drawn to match the one on the old MacBook Pro. Slide, and every button and notch ticks under your finger, using the trackpad's own haptic motor.

Think of it like the Dynamic Island, but for your fingers. It's a little companion to whatever app you're in: it shows up when you reach for it, has the few things you'd want right then, and folds away when you lift.

## get it

1. Download [Trackbar.dmg](https://github.com/nithinaru/trackbar/releases/latest/download/Trackbar.dmg) and drag Trackbar into Applications.
2. Open it. macOS will block it the first time, because it isn't signed with a paid Apple developer account. Go to **System Settings › Privacy & Security**, scroll down and click **Open Anyway**.
3. Trackbar walks you through the rest.

You need macOS 26 or later and a MacBook, or a Magic Trackpad.

It asks for Accessibility, which is how it holds the cursor still while you're on the strip, and for each app it shows things from. **Allow All** goes through them in one go. It's in the welcome, and under Permissions in settings.

<details>
<summary>rather build it yourself?</summary>

You need Xcode.

```sh
git clone https://github.com/nithinaru/trackbar
cd trackbar
./run.sh
```

Building it again resets the Accessibility switch. Turn it back on and you're good.

</details>

## use it

| do this | get this |
| --- | --- |
| rest on the top edge | the bar opens |
| slide | move between controls, with a tick at every edge |
| tap or press | push the button you're on |
| press a bit harder on volume or brightness | it opens into a slider, keep going to change it |
| press deeper on a key with a dot, or hold it | it unfolds. Share Screen in Teams turns into screen, window and sound. Not finished: it opens, but picking one doesn't share yet |
| ease off a slider without lifting | you're back on the bar, slide on to any other key |
| pause on a song, slides or a wheel, then slide | change it, one tick per notch |
| tap the little arrow | the whole control strip: media keys, Mission Control, Apps |
| press on your browser's tabs, then slide | go through them. ease off or lift and you're on that one |
| press lightly and hold on slides, text styles or Quick Look | see it first. ease off and it goes back, press all the way and it stays |
| press on Rewind, then slide | go back through everything you did, and forward again |
| lift | the bar folds away, after as long as you like |

The name of whatever you're on shows up right above it, so you don't have to learn the icons. Songs and tabs change when you let go. Two fingers still scroll, like always.

Rather use the bottom edge? Switch it in settings. Thumbs rest there, so the bar waits for a slide or a short rest before it opens.

## what's on it

The right side stays put: brightness, volume and mute. On a call, in any app, there's a mute key for your mic next to them, and it's red while you're muted. A red mic shows up in your menu bar too, so you know even when the bar's gone. Click it to unmute. The left belongs to the app you're in. Apps without a bar of their own get media keys and Mission Control.

<details>
<summary><b>see the bar for each app</b></summary>

| in | you get |
| --- | --- |
| Dia | your tabs with their site icons, back, forward, search, new tab, chat |
| Chrome, Safari, Arc | your tabs, back, forward, search, new tab |
| WhatsApp | new chat, search, previous and next chat, unread, archive, five emoji |
| Claude | back, forward, sidebar, new, search, previous and next chat, attach, dictate |
| Outlook | new, reply, reply all, forward, archive, flag, unread, mail, calendar |
| Teams | new chat, search, activity, chat, calendar. on a call: mute, camera, raise hand, share, leave (it asks first), activity, chat, calendar |
| Word | normal and three headings, bold, italic, underline, bullets, comment, track changes, focus |
| PowerPoint | present, your slides, new slide, duplicate, comment. While you're presenting: end, your slides, black screen, laser, pen |
| Excel | your sheets, AutoSum, currency, percent, number, filter, sort |
| Finder | back, forward, the four views, Quick Look, Get Info, new folder |
| Music, Spotify | previous, play, next, album cover, scrubber |
| Mail | new, reply, reply all, forward, archive, flag, read or unread |
| Messages | new message and nine emoji |
| Notes | new note, checklist, title, heading, body, bold, italic, underline |
| Calendar | today, day, week, month, year, a wheel through time, new event |
| Photos | favorite, a wheel through your photos, rotate, enhance, edit |
| Maps | where you are, search, food, coffee, gas, groceries, hotels, zoom wheel |
| Calculator | clear, plus or minus, percent, ÷ × − + = |
| Figma | zoom wheel, undo, redo, hide the UI |
| Final Cut, CapCut, iMovie, QuickTime, Resolve | play, jog wheel, undo |

</details>

## on a call

Teams, WhatsApp, your browser and any app you add have a second bar for when you're on a call in them. Pick **On a Call** on the app's page in settings and set it up like the other one.

## the next key

The colored key in the middle is a guess at what you want next, in the color of the app it's about. It joins the meeting that's starting, takes you back to your call or to Claude when it's waiting for you, saves what you changed, pastes what you just copied, sends the email you're writing, and learns what you usually do. In an app it doesn't know, Apple's on-device model picks from that app's menus.

It never changes while your finger's down, and anything that can't be taken back needs a proper click instead of a tap. It counts the names of the keys and apps you use, only on your Mac. **Forget Habits** in settings clears it, and you can switch the key off there too.

## you can feel it

Sliding along, a key that's on feels deeper than one that's off. The middle of a slider is a deeper notch, the ends are a wall, and it gets stronger as it gets louder. Muting is a thud, unmuting is two quick ones. Three in a row means it's asking if you're sure.

## make it yours

Open Trackbar from your apps. It starts with your Mac, and there's a switch for that in there too. Want a shortcut? Turn on **Settings Button** and there's a gear at the end of the bar.

- **Every bar has a page**, and so does the default one. Drag keys around, drag them off, or pull in one of the spares. While you're there, the real bar on your trackpad is the one you're editing.
- **New Shortcut** makes a key out of any keyboard shortcut, with your name and icon on it.
- **Emoji** are yours to pick. Click one to change it, or add more with New Emoji.
- **Add App** gives a bar to an app that doesn't have one.
- **Touch Bar or Glass.** The old black one, or Liquid Glass keys that follow light and dark.
- **Stays Open** is how long the bar hangs around after you lift, from half a second to ten.

Top or bottom edge, strip size and haptic strength are in there too. **F1** is film mode: ticks you can hear and a mini trackpad on screen (fn+F1 if yours does brightness).

## build a bar in

One that comes with the app is one small file. If you make one, open a pull request.

<details>
<summary>show me</summary>

Goes in `Sources/Trackbar/Bars`:

```swift
extension AppBar {
    static let reminders = AppBar(name: "Reminders", apps: ["com.apple.reminders"], controls: [
        .button("New Reminder", NSImage.touchBarAddTemplateName) { Do.key("n", .maskCommand) },
        .button("Undo", "arrow.uturn.backward") { Do.key("z", .maskCommand) },
        .button("Redo", "arrow.uturn.forward") { Do.key("z", [.maskCommand, .maskShift]) }.join,   // .join = touching the last one
    ])
}
```

Then add `.reminders` to `AppBar.all`. Icons are Apple's Touch Bar icons or SF Symbols. You've got 684 points, and `--check` tells you if you went over.

</details>

## how it works

- **touches:** a private macOS framework, MultitouchSupport, reports every finger about 120 times a second. A finger only counts if it lands in the strip.
- **ticks:** the same framework drives the haptic motor directly. Apple's public API has three fixed taps, so these are custom shapes: light for an edge, medium for a notch, firm for a press.
- **the cursor:** trackpad events get held back while you're on the strip. A plugged in mouse still works.
- **the bar:** drawn in SwiftUI at the real one's size, 1004 by 30 points, with the Touch Bar icons macOS still ships. No Xcode and no simulator. It never takes focus from your app.

## good to know

- Nothing you do gets sent anywhere. What the Next key learns stays on your Mac. The only thing it downloads is the album cover, from Spotify.
- Site icons come from the ones Dia, Chrome or Arc already saved on your Mac. Safari doesn't share its, so you get letters there.
- The Outlook keys are for Outlook's own shortcuts. If you switched it to Apple Mail's or Gmail's, some won't match.
- Teams' activity and chat keys open the first two things on its app bar, so if you moved those around you'll get something else. And if you switched Teams to Slack's or Zoom's shortcuts, most of its keys won't match.
- Teams and Outlook light up by what their own buttons say, so that only works in English.
- In WhatsApp and FaceTime the call key presses their own mute, so everyone can see you're muted. Everywhere else it mutes the mic itself, so the app you're calling with won't show it, and you get your mic back about ten seconds after you hang up. If your mic can't be muted (some USB and Bluetooth ones can't), the key doesn't show up.
- macOS asks once before it can talk to Spotify, Music, Finder, Word, PowerPoint, Excel or your browser. If you said no, it won't ask again, so you turn it on under Automation in System Settings.
- It leans on private frameworks, so a macOS update could break it, and it can't go on the App Store.
- After an update, macOS wants a fresh yes. Remove Trackbar from the Accessibility list with the minus button, then open it again.
- I've only tested it on a 14" M3 Pro. The app bars use each app's normal shortcuts, but most haven't been tried in the real apps yet.

## poke at it

```sh
.build/release/Trackbar --check                  # fake fingers through the real logic
.build/release/Trackbar --demo                   # fake finger on the real bar, prints the frame rate
.build/release/Trackbar --demo hammer            # switches apps as fast as it can, to shake out crashes
.build/release/Trackbar --shot out.png dia       # any bar or screen, + dark. names are in Shot.swift
./tools/release.sh                               # makes the dmg
./tools/probe.sh                                 # raw touches, cursor hold and haptics
```

## thanks

Trackbar was made by [Nithin Aruswamy](https://nithinaruswamy.com) ([GitHub](https://github.com/nithinaru), [original](https://github.com/nithinaru/trackbar)). This version is by [Bharat Vedula](https://www.diisruption.com/) ([GitHub](https://github.com/bt-vdla)).

[nospeaker](https://github.com/os6/nospeaker) for working out the haptic motor.

MIT license. Independent project, not affiliated with Apple.
