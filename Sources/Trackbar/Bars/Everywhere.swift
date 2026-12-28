// finder, the desktop, and any app without its own bar
extension AppBar {
    static let everywhere = AppBar(name: "Everywhere", apps: ["com.apple.finder"], controls: [
        .slider("Brightness", "sun.max.fill", get: { Do.brightness }, set: { Do.brightness = $0 }),
        .slider("Volume", "speaker.wave.2.fill", get: { Do.volume }, set: { Do.volume = $0 }),
        .button("Mute", "speaker.slash", onIcon: "speaker.slash.fill", isOn: { Do.muted }) { Do.muted.toggle() },
        // shows the album cover if spotify or music has something on
        Control(name: "Play or Pause", icon: "playpause.fill", kind: .button, width: 1, read: { Player.now() }, run: { Do.media(.play) }),
        .button("Mission Control", "rectangle.3.group.fill") { Do.missionControl() },
    ])
}
