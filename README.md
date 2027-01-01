<p align="center">
  <img src="docs/icon.png" width="128" alt="a little apple holding a glass bar">
</p>

<h1 align="center">trackbar</h1>

<p align="center">your macbook trackpad is a touch bar now. and you can feel the buttons.</p>

<p align="center">made by <a href="https://github.com/nithinaru">Nithin Aruswamy</a>. this is <a href="https://github.com/bt-vdla">Bharat Vedula</a>'s fork of <a href="https://github.com/nithinaru/trackbar">the original</a>.</p>

<picture><source media="(prefers-reduced-motion: reduce)" srcset="docs/still/hero.webp"><img src="docs/hero.webp" alt="A finger lands on the top edge of the trackpad and a Touch Bar opens. It goes through browser tabs, turns the volume up, scrubs a song and picks an emoji"></picture>

Rest a finger on the top edge of your trackpad and a Touch Bar opens at the bottom of the screen, drawn to match the one on the old MacBook Pro. Slide, and every button and notch ticks under your finger, using the trackpad's own haptic motor.

Think of it like the Dynamic Island, but for your fingers. It's a little companion to whatever app you're in: it shows up when you reach for it, has the few things you'd want right then, and folds away when you lift.

## get it

There's no download of this version yet, so you build it. [The original](https://github.com/nithinaru/trackbar/releases/latest) has one. You need Xcode, macOS 26 or later, and a MacBook or a Magic Trackpad. Got the original installed? Quit it first, this one takes its place.

```sh
git clone https://github.com/bt-vdla/trackbar
cd trackbar
swift build -c release
tools/bundle.sh .build/release/Trackbar /Applications/Trackbar.app
open /Applications/Trackbar.app
```

Trackbar walks you through the rest. It asks for Accessibility, which is how it holds the cursor still while you're on the strip, for each app it shows things from, and for your calendar, so the Next key can join your meetings. **Allow All** goes through them in one go. It's in the welcome, and under Permissions in settings.

To update, quit Trackbar, run `git pull` in that folder, then the last three lines again.

## use it

| do this | get this |
| --- | --- |
| rest on the top edge | the bar opens |
| slide | move between controls, with a tick at every edge |
| tap or press | push the button you're on |
| press a bit harder on volume or brightness | it opens into a slider, keep going to change it |
| press deeper on a key with a dot, or hold it | it unfolds. Share Screen in Teams turns into screen, window and sound. Not finished: it opens, but picking one doesn't share yet |
| ease off a slider without lifting | you're back on the bar, slide on to any other key |
| pause on slides or a wheel, then slide | change it, one tick per notch |
| press on a song, then slide | scrub it. ease off or lift and it jumps there |
| tap the far right corner | you're back in the app you were just in |
| press the corner, then slide | every app you've got open, newest first. lift and you're in it |
| tap the little arrow | the whole control strip: media keys, Mission Control, Apps |
| press on your browser's tabs, then slide | go through them. ease off or lift and you're on that one |
| press lightly and hold on slides, text styles or Quick Look | see it first. ease off and it goes back, press all the way and it stays |
| press on Rewind, then slide | go back through everything you did, and forward again |
| lift | the bar folds away, after as long as you like |

The name of whatever you're on shows up right above it, so you don't have to learn the icons. Songs and tabs change when you let go. Two fingers still scroll, like always.

Rather use the bottom edge? Switch it in settings. Thumbs rest there, so the bar waits for a slide or a short rest before it opens.

## every app has its own bar

![The bars for Dia, WhatsApp, Claude, Outlook, a Teams call, Word, PowerPoint, Excel, Finder and Music](docs/bars.png)

From the top: Dia, WhatsApp, Claude, Outlook, a Teams call, Word, PowerPoint, Excel, Finder and Music. The left belongs to the app you're in. The colored key is [a guess at what's next](#the-next-key). The right side stays put: Rewind, brightness, volume, mute and the app you were just in. Apps without a bar of their own get media keys and Mission Control. The pictures are from before the corner key.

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

## you can feel it

<picture><source media="(prefers-reduced-motion: reduce)" srcset="docs/still/keys.webp"><img src="docs/keys.webp" alt="Close up of the Word bar. Heading 1, bold, italic and track changes light up white as they get pressed"></picture>

Every key says its name as you slide over it, and lights up while it's on. A key that's on feels deeper than one that's off. The middle of a slider is a deeper notch, the ends are a wall, and it gets stronger as it gets louder. Muting is a thud, unmuting is two quick ones. Three in a row means it's asking if you're sure.

## press for more

<picture><source media="(prefers-reduced-motion: reduce)" srcset="docs/still/volume.webp"><img src="docs/volume.webp" alt="Close up of the volume key opening into a slider as it gets pressed, going down and up, then folding back as the finger eases off"></picture>

Press a bit harder on volume or brightness and the key opens into a slider under your finger. Ease off and it folds back, without lifting.

## your tabs, in your fingers

<picture><source media="(prefers-reduced-motion: reduce)" srcset="docs/still/tabs.webp"><img src="docs/tabs.webp" alt="Close up of browser tabs with their site icons. The one under the finger opens up to show its title"></picture>

Press and slide, and they roll by with their own site icons. Stop on the one you want and ease off.

## back to any app

The far right corner shows the app you were just in. Tap it and you're back. Press it and it opens into everything you've got open, newest under your finger. Slide left to go further back, and lift on the one you want. Changed your mind? Slide well away from the edge. There's a switch for it in settings.

## the next key

<picture><source media="(prefers-reduced-motion: reduce)" srcset="docs/still/next.webp"><img src="docs/next.webp" alt="Close up of the Next key turning from a blue Save into a purple Join for a meeting in 2 minutes, then into an orange key that goes back to Claude"></picture>

The colored key in the middle is a guess at what you want next, in the color of the app it's about. It joins the meeting that's starting, takes you back to your call or to Claude when it's waiting for you, saves what you changed, pastes what you just copied, sends the email you're writing, and learns what you usually do. In an app it doesn't know, Apple's on-device model picks from that app's menus, if Apple Intelligence is on and your Mac's in English.

It never changes while your finger's down, and anything that can't be taken back needs a proper click instead of a tap. It counts the names of the keys and apps you use, only on your Mac. **Forget Habits** in settings clears it, and you can switch the key off there too.

## rewind

<picture><source media="(prefers-reduced-motion: reduce)" srcset="docs/still/rewind.webp"><img src="docs/rewind.webp" alt="Close up of the Rewind key opening into a wheel. Sliding left goes six steps back, sliding right comes forward again"></picture>

Press on Rewind and slide left to go back through everything you did, one tick a step. Slide right to come forward again. It's the app's own undo and redo, so it works wherever those do.

## on a call

<picture><source media="(prefers-reduced-motion: reduce)" srcset="docs/still/call.webp"><img src="docs/call.webp" alt="Close up of the Teams call bar. Leave asks first, and the mic key turns red when it is muted"></picture>

There's a mute key for your mic near the end of the bar, in any app, and it's red while you're muted. A red mic shows up in your menu bar too, so you know even when the bar's gone. Click it to unmute.

Teams, WhatsApp, your browser and any app you add have a second bar for when you're on a call in them. Pick **On a Call** on the app's page in settings and set it up like the other one.

## black or glass

<picture><source media="(prefers-reduced-motion: reduce)" srcset="docs/still/glass.webp"><img src="docs/glass.webp" alt="Close up of the glass bar with emoji keys bending the colors behind them, going from light to dark"></picture>

You start with the black one, drawn to match the real Touch Bar. The other one is Liquid Glass, and it follows light and dark. Switch in settings.

## make it yours

<picture><source media="(prefers-reduced-motion: reduce)" srcset="docs/still/settings.webp"><img src="docs/settings.webp" alt="The Finder page in settings. The Screenshot key gets dragged onto the bar, and Reset puts it back"></picture>

Open Trackbar from your apps. It starts with your Mac, and there's a switch for that in there too. Want a shortcut? Turn on **Settings Button** and there's a gear near the end of the bar.

- **Every bar has a page**, and so does the default one. Drag keys around, drag them off, or pull in one of the spares. While you're there, the real bar on your trackpad is the one you're editing.
- **New Shortcut** makes a key out of any keyboard shortcut, with your name and icon on it.
- **Emoji** are yours to pick. Click one to change it, or add more with New Emoji.
- **Add App** gives a bar to an app that doesn't have one.
- **Stays Open** is how long the bar hangs around after you lift, from half a second to ten.

Top or bottom edge, strip size and haptic strength are in there too. **F1** is film mode: ticks you can hear and a mini trackpad on screen (fn+F1 if yours does brightness).

## build a bar in

One that comes with the app is one small file. If you make one, open a pull request.

<details>
<summary>show me</summary>

Goes in `Sources/Trackbar/Bars`:

```swift
import AppKit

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
- **the bar:** drawn in SwiftUI to the real one's measurements, 1004 by 30 points plus room for the Next key, with the Touch Bar icons macOS still ships. It isn't Xcode's simulator. It never takes focus from your app.

## good to know

- Nothing you do gets sent anywhere. What the Next key learns stays on your Mac. The only thing it downloads is the album cover, from Spotify.
- Site icons come from the ones Dia, Chrome or Arc already saved on your Mac. Safari doesn't share its, so you get letters there.
- The Outlook keys are for Outlook's own shortcuts. If you switched it to Apple Mail's or Gmail's, some won't match.
- Teams' activity and chat keys open the first two things on its app bar, so if you moved those around you'll get something else. And if you switched Teams to Slack's or Zoom's shortcuts, most of its keys won't match.
- Teams, Outlook, WhatsApp, Claude and Photos light up by what their own buttons and menus say, so that only works in English. Same for the Next key's Send, and for knowing Claude's waiting.
- In WhatsApp and FaceTime the call key presses their own mute, so everyone can see you're muted. Everywhere else it mutes the mic itself, so the app you're calling with won't show it, and you get your mic back about ten seconds after you hang up. If your mic can't be muted (some USB and Bluetooth ones can't), the key doesn't show up.
- macOS asks once before it can talk to Spotify, Music, Finder, Word, PowerPoint, Excel or your browser. If you said no, it won't ask again, so you turn it on under Automation in System Settings.
- It leans on private frameworks, so a macOS update could break it, and it can't go on the App Store.
- After an update, macOS wants a fresh yes. Remove Trackbar from the Accessibility list with the minus button, then open it again.
- The clips up there are the real bar with a scripted finger, and made-up tabs, songs and meetings.
- It's only been tested on 14" MacBook Pros. The app bars use each app's normal shortcuts, but most haven't been tried in the real apps yet.

## poke at it

```sh
./run.sh                                         # builds it and runs it without installing
.build/release/Trackbar --check                  # fake fingers through the real logic
.build/release/Trackbar --demo                   # fake finger on the real bar, prints the frame rate
.build/release/Trackbar --demo hammer            # switches apps as fast as it can, to shake out crashes
.build/release/Trackbar --shot out.png dia       # any bar or screen, + dark. names are in Shot.swift
./tools/release.sh                               # makes the dmg
./tools/probe.sh                                 # raw touches, cursor hold and haptics
```

## who made it

**[Nithin Aruswamy](https://nithinaruswamy.com)** made Trackbar ([GitHub](https://github.com/nithinaru), [original](https://github.com/nithinaru/trackbar)). The idea is Nithin's, and so is everything this version stands on: reading the trackpad, the haptic ticks, holding the cursor still, the Liquid Glass bar, the first app bars with their scrubbers, tabs and wheels, the welcome, film mode, and the little apple holding a glass bar. If you like this, [star the original](https://github.com/nithinaru/trackbar). It has a ready-made download too.

**[Bharat Vedula](https://www.diisruption.com/)** made this fork ([GitHub](https://github.com/bt-vdla)). It adds the black Touch Bar look, key names, pressing deeper, the Next key, Rewind, going back to any app, muting on calls, the settings window, and bars for WhatsApp, Claude, Outlook, Teams, Word, PowerPoint, Excel, Finder, Mail, Messages, Notes, Calendar, Photos, Maps and Calculator.

[nospeaker](https://github.com/os6/nospeaker) worked out the haptic motor.

[MIT license](LICENSE), © 2026 Nithin Aruswamy. Independent project, not affiliated with Apple.
