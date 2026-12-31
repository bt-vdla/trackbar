import AppKit

// the desktop's got finder. this is any app without its own bar
extension AppBar {
    static let everywhere = AppBar(name: "Everywhere", apps: [], controls: [
        .button("Previous", NSImage.touchBarRewindTemplateName) { Do.media(.previous) },
        // shows the album cover if spotify or music has something on
        Control(name: "Play or Pause", icon: NSImage.touchBarPlayPauseTemplateName, onIcon: NSImage.touchBarPauseTemplateName, kind: .button, width: 76,
                read: { Player.now() }, run: { Do.media(.play) }).join,
        .button("Next", NSImage.touchBarFastForwardTemplateName) { Do.media(.next) }.join,
        .button("Mission Control", "rectangle.3.group", width: 72) { Do.missionControl() },
    ])
}
