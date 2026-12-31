import AppKit

// TODO: not working yet. the names below are from a screenshot, and teams' share menu never turned up in what we can read, so nothing gets pressed.
// next: look at it with the menu really open. it might be in a window Buttons.scan doesn't go through

// what's in teams' own share menu, so you can pick from the bar. it opens that menu and presses what you picked in there. english only, like the rest of teams.
// it's slow to look through, so it's got its own line to wait in
enum Share {
    private static let q = DispatchQueue(label: "share", qos: .userInitiated), lock = Lock()
    private static let teams = "com.microsoft.teams2"
    private static var heard = false
    static var sound: Bool { lock.with { heard } }   // what the switch said last

    static func has(_ s: Buttons.Seen, _ words: [String]) -> Bool { words.contains { w in s.names.contains { Buttons.starts($0, w) } } }
    static func sound(_ s: Buttons.Seen) -> Bool { has(s, ["Include sound", "Include computer sound", "Include system audio"]) }
    // "Window (8)", but not "Window options"
    static func tile(_ s: Buttons.Seen, _ w: String) -> Bool {
        s.names.contains { n in Buttons.starts(n, w) && n.dropFirst(w.count).allSatisfy { !$0.isLetter } || Buttons.starts(n, "Share " + w) }
    }

    private static func look() -> [Buttons.Seen] {
        NSRunningApplication.runningApplications(withBundleIdentifier: teams).first.map { Buttons.scan($0.processIdentifier) } ?? []
    }
    // the menu, open. nil if it won't
    private static func menu() -> [Buttons.Seen]? {
        var all = look()
        if !all.contains(where: sound) {
            guard NSWorkspaceFront.id == teams else { return nil }
            Do.key("e", [.maskCommand, .maskShift])
            for _ in 0..<12 where !all.contains(where: sound) { Thread.sleep(forTimeInterval: 0.15); all = look() }
        }
        guard let s = all.first(where: sound) else { return nil }
        lock.with { heard = s.on }
        return all
    }

    static func open() { q.async { _ = menu() } }
    static func flip() {
        lock.with { heard.toggle() }   // so it doesn't flicker while we check
        q.async {
            guard let s = menu()?.first(where: sound) else { return }
            AXUIElementPerformAction(s.e, kAXPressAction as CFString)
            Thread.sleep(forTimeInterval: 0.2)
            _ = menu()   // what it really did
        }
    }
    static func pick(_ w: String) {
        q.async {
            guard NSWorkspaceFront.id == teams, let s = menu()?.first(where: { tile($0, w) }) else { return NSSound.beep() }
            AXUIElementPerformAction(s.e, kAXPressAction as CFString)
        }
    }

    // what share screen unfolds into
    static func keys() -> [Control] {
        [
            .button("Press to Share Your Screen", "display", width: 128) { pick("Screen") }.with { $0.label = "Screen"; $0.shuts = true; $0.careful = true },
            .button("Share a Window", "macwindow", width: 136) { pick("Window") }.with { $0.label = "Window"; $0.shuts = true; $0.joined = true },
            .button("Include Sound", "square", onIcon: "checkmark.square.fill", width: 172, isOn: { sound }) { flip() }.with { $0.label = "Include Sound" },
        ]
    }
}
