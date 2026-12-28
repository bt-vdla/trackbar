import Foundation

extension AppBar {
    static let spotify = player("Spotify", "com.spotify.client", length: "(duration of current track) / 1000")
    static let music = player("Music", "com.apple.Music", length: "duration of current track")

    private static func player(_ name: String, _ app: String, length: String) -> AppBar {
        let tell = "tell application id \"\(app)\" to "
        let song = """
        tell application id "\(app)"
            if player state is stopped then return {0, 0, "Nothing playing"}
            return {player position, \(length), (name of current track) & " · " & (artist of current track)}
        end tell
        """
        return AppBar(name: name, apps: [app], controls: [
            .button("Previous", "backward.fill") { _ = Do.script(tell + "previous track", keep: true) },
            .button("Play or Pause", "play.fill", onIcon: "pause.fill",
                    isOn: { Do.script(tell + "return player state is playing", keep: true).0?.booleanValue ?? false }) { _ = Do.script(tell + "playpause", keep: true) },
            .button("Next", "forward.fill") { _ = Do.script(tell + "next track", keep: true) },
            .song("Song", get: {
                let (r, denied) = Do.script(song, keep: true)
                guard let r, r.numberOfItems == 3 else { return Reading(title: denied ? Do.needsOK : "Nothing playing") }
                let at = r.atIndex(1)?.doubleValue ?? 0, len = r.atIndex(2)?.doubleValue ?? 0
                return Reading(value: len > 0 ? min(at / len, 1) : 0, title: r.atIndex(3)?.stringValue ?? "", seconds: len)
            }, set: { v in
                // ask for the length again, the song might've changed under us. always write the number the same way, whatever the locale
                let f = String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), v)
                _ = Do.script("tell application id \"\(app)\" to set player position to (\(f) * (\(length)))")
            }),
        ])
    }
}
