import AppKit

// the bit on the right that's always there, and the full width one its arrow opens
extension AppBar {
    static let strip = share([
        Control(name: "More", icon: "chevron.compact.left", kind: .button, width: 15, flips: true),
        rewind.join,
        light.with { $0.opens = stripWidth }.join,
        sound.with { $0.opens = stripWidth }.join,
        mute.join,
        last.join,
    ])

    static let more = AppBar(name: "Control Strip", apps: [], controls: [
        Control(name: "Close", icon: "xmark.circle.fill", kind: .button, width: 44, flips: true),
        .button("Dimmer", "sun.small", width: 66) { Do.brightness = max(Do.brightness - notch, 0) }.with { $0.level = true; $0.read = light.read },
        .button("Brighter", "sun.full", width: 66) { Do.brightness = min(Do.brightness + notch, 1) }.with { $0.level = true; $0.read = light.read }.join,
        .button("Mission Control", "rectangle.3.group", width: 66) { Do.missionControl() },
        .button("Apps", "square.grid.3x3.fill", width: 66) { Do.open("com.apple.apps.launcher") }.join,
        .button("Previous", NSImage.touchBarRewindTemplateName, width: 66) { Do.media(.previous) },
        .button("Play or Pause", NSImage.touchBarPlayPauseTemplateName, onIcon: NSImage.touchBarPauseTemplateName, width: 66, isOn: { Player.glance() }) { Do.media(.play) }.join,
        .button("Next", NSImage.touchBarFastForwardTemplateName, width: 66) { Do.media(.next) }.join,
        mute.with { $0.width = 66 },
        .button("Quieter", NSImage.touchBarVolumeDownTemplateName, width: 66) { Do.volume = max(Do.volume - notch, 0) }.with { $0.level = true; $0.read = sound.read }.join,
        .button("Louder", NSImage.touchBarVolumeUpTemplateName, width: 66) { Do.volume = min(Do.volume + notch, 1) }.with { $0.level = true; $0.read = sound.read }.join,
    ], strip: [])

    private static let notch = 1.0 / 16   // same as the keys
    private static let light = Control.slider("Brightness", "sun", get: { Do.brightness }, set: { Do.brightness = $0 }).with { $0.level = true }
    private static let sound = Control.slider("Volume", "volume", get: { Do.volume }, set: { Do.volume = $0 }).with { $0.level = true; $0.read = { Reading(value: Do.volume, hushed: Do.muted) } }
    private static let mute = Control.button("Mute", "speaker.fill") { Do.hush(!Do.silent) }.lit("speaker.slash.fill") { Do.silent }.with { $0.onName = "Unmute" }
    static let mic = Control.button("Mute Me", NSImage.touchBarAudioInputTemplateName, onIcon: NSImage.touchBarAudioInputMuteTemplateName, isOn: { Call.muted }) { Call.muted.toggle() }
        .with { $0.onName = "Unmute Me"; $0.onFill = 0xD93A2F }

    static let rewind = Control(name: "Rewind", icon: "clock.arrow.circlepath", kind: .jog(every: 0.022), width: 60, read: { Rewind.read() })
        .with { $0.opens = stripWidth; $0.onApp = true; $0.tries = { Rewind.step($0) } }

    // in the corner, so you can hit it without looking. tap and you're back where you were. press, and there's everything else you've got open,
    // the newest under your finger. slide left to go further back, and let go to go there
    static let lastApp = "Last App"
    static let last = Control(name: lastApp, icon: "square.on.square", kind: .picker, width: 60, read: { Recent.read() }, run: { Recent.back() }, pick: { r in if r.ids.indices.contains(r.index) { Do.open(r.ids[r.index]) } })
        .with { $0.opens = stripWidth }

    static let gear = Control.button("Trackbar Settings", "gearshape.fill") { DispatchQueue.main.async { Settings.shared.open() } }

    // however many there are, they split the same room. so your app's keys never move
    private static func share(_ keys: [Control]) -> [Control] {
        let n = Double(keys.count - 1), w = (stripWidth - keys[0].width - n * seam) / n
        return keys.enumerated().map { i, c in i == 0 ? c : c.with { $0.width = w } }
    }
    private func ending(_ keys: [Control]) -> AppBar {
        var b = self
        b.controls = controls[..<tail] + AppBar.share(keys)
        return b
    }

    // settings near the end, if you want it
    func geared(_ on: Bool) -> AppBar { on && tail < controls.count ? ending(AppBar.before(last: [AppBar.gear.join], Array(controls[tail...]))) : self }
    // the corner's taken
    private static func before(last new: [Control], _ keys: [Control]) -> [Control] { keys.filter { $0.id != lastApp } + new + keys.filter { $0.id == lastApp } }
    // without the smart key, or rewind, or the one that goes back, if you'd rather
    func having(next: Bool, rewind: Bool, last: Bool = true) -> AppBar {
        guard tail < controls.count else { return self }
        var b = rewind && last ? self : ending(controls[tail...].filter { $0.id != AppBar.rewind.id || rewind }.filter { $0.id != AppBar.lastApp || last })
        if !next, b.tail > b.mine { b.controls.remove(at: b.mine) }
        return b
    }

    // what a key unfolds into. the strip stays as it is
    static let folded = "Unfolded"
    func unfolding(_ c: Control) -> AppBar? {
        guard let keys = c.deep?(), mine < controls.count else { return nil }
        var b = AppBar(name: c.name, apps: apps, id: AppBar.folded, controls: [Control(name: "Back to \(name)", icon: "xmark.circle.fill", kind: .button, width: 44, flips: true)] + keys)
        b.controls = Array(b.controls[..<b.mine] + controls[mine...])
        return b
    }

    // on a call there's one for your mic too
    func calling(_ on: Bool) -> AppBar {
        guard on != controls.contains(where: { $0.id == AppBar.mic.id }) else { return self }
        // the full width one's all keys and no strip
        guard mine < controls.count else {
            return AppBar(name: name, apps: apps, id: id, controls: on ? controls + [AppBar.mic.with { $0.width = 66 }] : controls.filter { $0.id != AppBar.mic.id }, strip: [])
        }
        var keys = controls[tail...].filter { $0.id != AppBar.mic.id }
        if on { keys.insert(AppBar.mic.join, at: keys.firstIndex { [AppBar.gear.id, AppBar.lastApp].contains($0.id) } ?? keys.count) }
        return ending(keys)
    }
}
