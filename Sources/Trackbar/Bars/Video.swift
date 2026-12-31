import AppKit

// anything where space plays and the arrow keys step a frame
extension AppBar {
    static let video = AppBar(name: "Video", apps: ["com.apple.FinalCut", "com.apple.FinalCutApp", "com.lemon.lvoverseas", "com.apple.iMovieApp", "com.apple.QuickTimePlayerX",
                                                    "com.blackmagic-design.DaVinciResolve"], controls: [
        .button("Play or Pause", NSImage.touchBarPlayPauseTemplateName) { Do.key(49) },
        .jog("Frames", "film", every: 0.02, width: 460) { Do.key($0 > 0 ? 124 : 123) },
        .button("Undo", "arrow.uturn.backward") { Do.key("z", .maskCommand) },
    ])
}
