import AppKit

extension AppBar {
    static let spotify = player(.spotify)
    static let music = player(.music)

    private static func player(_ p: Player) -> AppBar {
        AppBar(name: p.name, apps: [p.app], controls: [
            .button("Previous", NSImage.touchBarRewindTemplateName, width: 54) { p.tell("previous track") },
            .button("Play or Pause", NSImage.touchBarPlayTemplateName, onIcon: NSImage.touchBarPauseTemplateName, width: 54, isOn: { p.playing }) { p.tell("playpause") }.join,
            .button("Next", NSImage.touchBarFastForwardTemplateName, width: 54) { p.tell("next track") }.join,
            .song("Song", get: { p.song() }, set: { p.seek($0) }),
        ])
    }
}

// spotify and music speak nearly the same applescript
struct Player {
    let name: String, app: String
    let length: String   // in seconds
    let art: String      // spotify gives a link, music an id we look the picture up with

    static let spotify = Player(name: "Spotify", app: "com.spotify.client", length: "(duration of current track) / 1000", art: "artwork url of current track")
    static let music = Player(name: "Music", app: "com.apple.Music", length: "duration of current track", art: "persistent ID of current track")

    var running: Bool { Do.running(app) }
    // running check first, or asking a closed app opens it
    var playing: Bool { running && ask("return player state is playing").0?.booleanValue ?? false }
    func tell(_ what: String) { if running { _ = ask(what) } }
    private func ask(_ what: String) -> (NSAppleEventDescriptor?, denied: Bool) { Do.script(app, "tell application id \"\(app)\" to \(what)", keep: true) }

    func song() -> Reading {
        guard running else { return Reading(title: "Nothing playing") }
        // ads, radio and local files are all missing something, so every bit gets its own try
        let (r, denied) = Do.script(app, """
        tell application id "\(app)"
            if player state is stopped then return {}
            set {a, l, n, b, c} to {0, 0, "", "", ""}
            try
                set a to player position
            end try
            try
                set l to \(length)
            end try
            try
                set n to name of current track
            end try
            try
                set b to artist of current track
            end try
            try
                set c to \(art)
            end try
            return {a, l, n, b, c, player state is playing}
        end tell
        """, keep: true)
        guard let r, r.numberOfItems == 6 else { return Reading(title: denied ? Do.needsOK : "Nothing playing") }
        func text(_ i: Int) -> String { r.atIndex(i)?.stringValue ?? "" }
        func number(_ i: Int) -> Double { let v = r.atIndex(i)?.doubleValue ?? 0; return v.isFinite ? max(v, 0) : 0 }
        let at = number(1), len = number(2)
        return Reading(value: len > 0 ? min(at / len, 1) : 0, on: r.atIndex(6)?.booleanValue ?? false, title: text(3).isEmpty ? name : text(3),
                       by: text(4), cover: cover(text(5)), seconds: len)
    }

    private func cover(_ key: String) -> Cover? {
        if app == Player.spotify.app { return Cover.from(url: key) }
        return Cover.from(id: key) { Do.script(app, "tell application id \"\(app)\" to return raw data of artwork 1 of current track", keep: true).0?.data }
    }

    func seek(_ v: Double) {
        guard running else { return }
        // ask for the length again, the song might've changed under us. always write the number the same way, whatever the locale
        let f = String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), v)
        _ = Do.script(app, "tell application id \"\(app)\" to set player position to (\(f) * (\(length)))")
    }

    // what's on right now, for the everywhere bar. never the reason macOS asks for permission
    static func now() -> Reading {
        let up = [spotify, music].filter { $0.running && $0.allowed }
        guard let p = up.first(where: \.playing) ?? up.first else { return Reading() }
        return p.song()
    }
    // is anything playing? for the control strip, which can't wait for an app. so it's what we heard last time, and we go ask again
    static func glance() -> Bool {
        Do.q.async { let on = now().on; lock.with { heard = on } }
        return lock.with { heard }
    }
    private static let lock = Lock()
    private static var heard = false
    private var allowed: Bool { Permissions.look(app) == .on }
}
