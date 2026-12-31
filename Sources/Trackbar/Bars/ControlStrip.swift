import AppKit

// the bit on the right that's always there, and the full width one its arrow opens
extension AppBar {
    static let strip = share([
        Control(name: "More", icon: "chevron.compact.left", kind: .button, width: 15, flips: true),
        light.with { $0.opens = stripWidth }.join,
        sound.with { $0.opens = stripWidth }.join,
        mute.join,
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

    static let gear = Control.button("Trackbar Settings", "gearshape.fill") { DispatchQueue.main.async { Settings.shared.open() } }

    // however many there are, they split the same room. so your app's keys never move
    private static func share(_ keys: [Control]) -> [Control] {
        let n = Double(keys.count - 1), w = (stripWidth - keys[0].width - n * seam) / n
        return keys.enumerated().map { i, c in i == 0 ? c : c.with { $0.width = w } }
    }
    private func ending(_ keys: [Control]) -> AppBar {
        var b = self
        b.controls = controls[..<mine] + AppBar.share(keys)
        return b
    }

    // settings on the end, if you want it
    func geared(_ on: Bool) -> AppBar { on && mine < controls.count ? ending(controls[mine...] + [AppBar.gear.join]) : self }

    // on a call there's one for your mic too
    func calling(_ on: Bool) -> AppBar {
        guard on != controls.contains(where: { $0.id == AppBar.mic.id }) else { return self }
        // the full width one's all keys and no strip
        guard mine < controls.count else {
            return AppBar(name: name, apps: apps, id: id, controls: on ? controls + [AppBar.mic.with { $0.width = 66 }] : controls.filter { $0.id != AppBar.mic.id }, strip: [])
        }
        var keys = controls[mine...].filter { $0.id != AppBar.mic.id }
        if on { keys.insert(AppBar.mic.join, at: keys.last?.id == AppBar.gear.id ? keys.count - 1 : keys.count) }
        return ending(keys)
    }
}
