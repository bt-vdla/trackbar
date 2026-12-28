<img src="docs/icon.png" width="128" alt="a little apple holding a glass bar">

# trackbar

ur macbook trackpad can be a touch bar. and you can feel the buttons.

Rest a finger on the top edge of the trackpad and a glass bar shows up at the bottom of your screen. Every button edge and slider notch is a real tick from the trackpad's haptic motor. The bar changes with the app you're in.

![the bars](docs/bars.png)

## run it

Needs macOS 26 and Xcode.

```sh
./run.sh
```

Turn on Trackbar in Accessibility when it asks. That's what lets it keep the cursor still while you're on the strip. The first time you use the Spotify, Music or browser bar, macOS also asks if Trackbar can control that app.

## use it

- **rest** on the top edge: the bar fades in
- **slide**: move between controls, tick on every edge
- **tap or press** a button: does the thing. you can slide to it, lift, then tap roughly the same spot
- **pause on a slider**, or land on it when the bar's already up: you've got it. slide to change it
- **tabs and songs** change when you let go
- strip size, haptic strength and per-app switches are in the menu bar
- **F1** is film mode: ticks you can hear, and a mini trackpad on screen (fn+F1 if yours does brightness)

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

If you make one, send it to me.

## poke at it

```sh
.build/release/Trackbar --check                  # fake fingers through the real logic
.build/release/Trackbar --demo                   # fake finger on the real bar, prints the frame rate
.build/release/Trackbar --shot out.png spotify   # finder spotify chrome figma video settings setup error film, + dark
./tools/probe.sh                                 # raw touches, cursor hold and haptics
```

Reads the trackpad and drives the motor through private macOS frameworks, so an update could break it. The motor trick comes from [nospeaker](https://github.com/os6/nospeaker).
