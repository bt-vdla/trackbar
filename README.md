<p align="center">
  <img src="docs/icon.png" width="128" alt="a little apple holding a glass bar">
</p>

<h1 align="center">trackbar</h1>

<p align="center">your macbook trackpad is a touch bar now. and you can feel the buttons.</p>

![the bars](docs/bars.png)

Rest a finger on the top edge of your trackpad and a glass bar opens at the bottom of the screen. Slide, and every button and notch ticks under your finger. It's the trackpad's own haptic motor, the same one that fakes the click. The bar changes with the app you're in.

## run it

You need a MacBook on macOS 26, and Xcode.

```sh
git clone https://github.com/nithinaru/trackbar
cd trackbar
./run.sh
```

Turn on Trackbar in Accessibility when it asks. That's how it holds the cursor still while you're on the strip.

## use it

| do this | get this |
| --- | --- |
| rest on the top edge | the bar opens |
| slide | move between controls, with a tick at every edge |
| tap or press | push the button you're on |
| pause on a slider, then slide | change it, one tick per notch |
| lift | the bar folds away |

Songs and tabs change when you let go. Two fingers still scroll, like always.

Rather use the bottom edge? Switch it in the menu bar. Thumbs rest there, so the bar waits for a slide or a short rest before it opens.

## what's on it

| in | you get |
| --- | --- |
| Spotify, Music | album cover, scrubber, previous, play, next |
| Chrome, Safari, Arc, Dia | slide through your tabs, back, forward, new tab |
| Figma | zoom wheel, undo, redo, hide the UI |
| Final Cut, CapCut | jog wheel, play, undo |
| everywhere else | brightness, volume, mute, play, Mission Control |

Top or bottom edge, strip size, haptic strength and a switch for each app are in the menu bar. **F1** is film mode: ticks you can hear and a mini trackpad on screen (fn+F1 if yours does brightness).

## add your own app

One small file in `Sources/Trackbar/Bars`:

```swift
extension AppBar {
    static let notes = AppBar(name: "Notes", apps: ["com.apple.Notes"], controls: [
        .button("New Note", "square.and.pencil") { Do.key(45, .maskCommand) },   // cmd N
        .button("Undo", "arrow.uturn.backward") { Do.key(6, .maskCommand) },
        .jog("Text Size", "textformat.size") { Do.key($0 > 0 ? 24 : 27, .maskCommand) },
        .slider("Volume", "speaker.wave.2.fill", get: { Do.volume }, set: { Do.volume = $0 }),
    ])
}
```

Then add `.notes` to `AppBar.all`. Icons are SF Symbols, numbers are key codes.

If you make one, open a pull request.

## how it works

- **touches:** a private macOS framework, MultitouchSupport, reports every finger about 120 times a second. A finger only counts if it lands in the strip.
- **ticks:** the same framework drives the haptic motor directly. Apple's public API has three fixed taps, so these are custom shapes: light for an edge, medium for a notch, firm for a press.
- **the cursor:** trackpad events get held back while you're on the strip. A plugged in mouse still works.
- **the glass:** one real Liquid Glass panel in SwiftUI. It never takes focus from your app.

## good to know

- Nothing you do gets recorded or sent anywhere. The only thing it downloads is the album cover, from Spotify.
- macOS asks once before it can talk to Spotify, Music or your browser.
- It leans on private frameworks, so a macOS update could break it, and it can't go on the App Store.
- Building it again resets the Accessibility switch. Turn it back on and you're good.
- I've only tested it on a 14" M3 Pro. The Figma, Arc, Final Cut and CapCut bars use their normal shortcuts, but I haven't tried them in the real apps yet.

## poke at it

```sh
.build/release/Trackbar --check                  # fake fingers through the real logic
.build/release/Trackbar --demo                   # fake finger on the real bar, prints the frame rate
.build/release/Trackbar --shot out.png spotify   # finder spotify chrome figma video settings setup error film, + dark
./tools/probe.sh                                 # raw touches, cursor hold and haptics
```

## thanks

[nospeaker](https://github.com/os6/nospeaker) for working out the haptic motor.

MIT license. Independent project, not affiliated with Apple.
