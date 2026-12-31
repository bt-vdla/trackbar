import AppKit

// one thing you could do next
struct Move {
    var id: String
    var word: String            // on the key
    var icon: String
    var says: String            // over the key, the whole story
    var app: String             // whose color it gets
    var score: Double
    var careful = false         // can't be taken back
    var key: String?            // the bar's own key, if it is one
    var peek: (() -> Void)?, unpeek: (() -> Void)?
    var run: () -> Void
}

// the smart key. everything that could be next puts its hand up, and the surest one gets it. all of it happens on your Mac. only for Do.q
enum Next {
    private static var known: [String: Move] = [:]      // the last few we showed, so you get what you saw
    private static var clip = (count: NSPasteboard.general.changeCount, app: "", at: -999.0, link: false)

    static func read() -> Reading {
        guard let me = NSWorkspace.shared.frontmostApplication, let id = me.bundleIdentifier, id != Bundle.main.bundleIdentifier else { return Reading() }
        guard let m = pick(moves(id, me)) else { return Reading() }
        if known.count > 12 { known = [:] }
        known[m.id] = m
        return Reading(title: m.word, by: m.says, ids: [m.id], fill: Tint.of(m.app), icon: m.icon, home: m.app == id ? "" : m.app, careful: m.careful)
    }
    static func pick(_ all: [Move]) -> Move? { all.max { $0.score < $1.score } }

    static func go(_ id: String) {
        guard let m = known[id] else { return }
        m.run()
        if m.id == "paste" || m.id == "link" { clip.at = -999 }
        if let k = m.key, let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier { Habits.did(k, in: app) }
    }
    static func peek(_ id: String) { known[id]?.peek?() }
    static func unpeek(_ id: String) { known[id]?.unpeek?() }
    static func keep(_ id: String) { if known[id]?.peek == nil { go(id) } }   // you're already there

    // --- who's putting their hand up ---
    private static func moves(_ id: String, _ me: NSRunningApplication) -> [Move] {
        noticeCopy(id)
        let bar = AppBar.all.first { $0.apps.contains(id) }
        var all: [Move?] = [meeting(), call(id), claude(id), pasting(id, bar), saving(id, me)]
        var ours = rules(id, bar)
        // a habit makes one of ours surer. but ours knows what to call it, like unmute when you're muted
        if let l = learned(id, bar) { if let i = ours.firstIndex(where: { $0.key == l.key }) { ours[i].score = max(ours[i].score, l.score) } else { all.append(l) } }
        all += ours
        if ours.isEmpty { all.append(Brain.guess(id, me)) }
        all.append(elsewhere(id, me))
        return all.compactMap { $0 }
    }

    // something's starting, or just has
    private static func meeting() -> Move? {
        guard let m = Meetings.soon() else { return nil }
        let mins = Int((m.start.timeIntervalSinceNow / 60).rounded()), when = mins > 0 ? "in \(mins) min" : mins == 0 ? "now" : "started \(-mins) min ago"
        return Move(id: "join" + m.link.absoluteString, word: "Join", icon: "video.fill", says: "Join \(m.title), \(when)", app: m.app, score: 100) { DispatchQueue.main.async { NSWorkspace.shared.open(m.link) } }
    }
    // you wandered off while you're on a call
    private static func call(_ id: String) -> Move? {
        guard let on = Call.room, on != id, let n = name(on) else { return nil }
        return visit(on, "Back to your call in \(n)", 90, id)
    }
    // it's stopped, waiting for you to say yes. we only take you there, because that's something you should read first
    private static func claude(_ id: String) -> Move? {
        let c = "com.anthropic.claudefordesktop"
        guard id != c, Do.running(c), Buttons.has(c, ["Allow once", "Always allow", "Allow for this", "Approve"]) else { return nil }
        return visit(c, "Claude's waiting for you", 95, id)
    }
    // you copied something over there, and now you're here. we know that you did, never what it was
    private static func noticeCopy(_ id: String) {
        let n = NSPasteboard.general.changeCount
        guard n != clip.count else { return }
        // you copied it before you came here, unless you've been here all along
        clip = (n, now() - arrived.at < 2 ? arrived.from : id, now(), false)
        let g = DispatchSemaphore(value: 0)
        Task.detached {
            let link = try? await NSPasteboard.general.detectedPatterns(for: [\.probableWebURL]).isEmpty == false
            Do.q.async { if clip.count == n { clip.link = link ?? false } }
            g.signal()
        }
        _ = g.wait(timeout: .now() + 0.2)
    }
    private static func pasting(_ id: String, _ bar: AppBar?) -> Move? {
        guard now() - clip.at < 60 else { return nil }
        if clip.link, bar?.controls.contains(where: { $0.id == "Tabs" }) == true {
            return Move(id: "link", word: "Open Link", icon: "link", says: "Open the link you copied in a new tab", app: id, score: 78) {
                Do.key("t", .maskCommand); Thread.sleep(forTimeInterval: 0.35); Do.key("v", .maskCommand); Thread.sleep(forTimeInterval: 0.12); Do.key(36)
            }
        }
        guard clip.app != id, Do.typing else { return nil }
        return Move(id: "paste", word: "Paste", icon: "document.on.clipboard", says: "Paste what you copied" + (name(clip.app).map { " in \($0)" } ?? ""), app: id, score: 75) { Do.key("v", .maskCommand) }
    }
    // the little dot in the red button
    private static func saving(_ id: String, _ me: NSRunningApplication) -> Move? {
        guard let w = get(AXUIElementCreateApplication(me.processIdentifier), kAXFocusedWindowAttribute), let c = get(w as! AXUIElement, kAXCloseButtonAttribute),
              get(c as! AXUIElement, kAXEditedAttribute) as? Bool == true else { return nil }
        return Move(id: "save", word: "Save", icon: "square.and.arrow.down", says: "Save your changes", app: id, score: 55) { Do.key("s", .maskCommand) }
    }
    // what you usually do after what you just did
    private static func learned(_ id: String, _ bar: AppBar?) -> Move? {
        guard let bar, let (k, sure) = Habits.next(in: id) else { return nil }
        return key(k, bar, id, 50 + 40 * sure, "You usually do this next")
    }
    // and where you usually go. or just the last place you were, so there's always something
    private static func elsewhere(_ id: String, _ me: NSRunningApplication) -> Move? {
        if let (to, sure) = Habits.place(after: id), Do.running(to), let n = name(to) { return visit(to, "You usually go to \(n) next", 30 + 30 * sure, id) }
        guard !arrived.from.isEmpty, arrived.from != id, Do.running(arrived.from), let n = name(arrived.from) else { return nil }
        return visit(arrived.from, "Back to \(n)", 10, id)
    }

    // --- what makes sense in each app ---
    private static func rules(_ id: String, _ bar: AppBar?) -> [Move] {
        guard let bar else { return [] }
        func k(_ n: String, _ s: Double = 50, _ says: String? = nil, word: String? = nil) -> Move? { key(n, bar, id, s, says, word: word) }
        switch bar.name {
        case "Outlook", "Mail":
            // there's only a send button while you're writing something
            if Buttons.has(id, ["Send"]) {
                let outlook = bar.name == "Outlook"
                return [Move(id: "send", word: "Send", icon: "paperplane.fill", says: "Send this email", app: id, score: 80, careful: true) {
                    outlook ? Do.key(36, .maskCommand) : Do.key("d", [.maskCommand, .maskShift])
                }]
            }
            if Habits.last(in: id, within: 90) == "send", let a = k("Archive", 60, "Archive the one you answered") { return [a] }
            return [k("Reply")].compactMap { $0 }
        case "PowerPoint":
            let on = reads(bar, "Present").on, s = reads(bar, "Slides"), end = !s.items.isEmpty && s.index == s.items.count - 1
            if on, end { return [k("Present", 85, "That was the last slide. End the show", word: "End Show")].compactMap { $0 } }
            if on { return [k("Next Slide", 85, word: "Next")].compactMap { $0 } }
            return [k("Present"), end ? k("New Slide", 52) : nil].compactMap { $0 }
        case "Word": return [Peek.selected > 0 ? k("Comment", 60, "Comment on what you've selected") : k("Comment", 30)].compactMap { $0 }
        case "Excel": return [k("AutoSum")].compactMap { $0 }
        case "Finder":
            let n = Do.script(id, "tell application id \"\(id)\" to return count of (get selection)", keep: true).0?.int32Value ?? 0
            return [n > 0 ? k("Quick Look", 52, n == 1 ? "Look at what you've selected" : "Look at all \(n) of them") : k("New Folder", 45)].compactMap { $0 }
        case "Teams":
            guard Call.here(id) else { return [k("New Chat", 45)].compactMap { $0 } }
            let quiet = reads(bar, "Mute Mic").on
            return [k("Mute Mic", 70, quiet ? "Unmute, so they can hear you" : "Mute your mic", word: quiet ? "Unmute" : "Mute")].compactMap { $0 }
        case "Music", "Spotify":
            let on = reads(bar, "Play or Pause").on
            return [on ? k("Next", 50, "Next song", word: "Next") : k("Play or Pause", 50, "Play", word: "Play")].compactMap { $0 }
        case "WhatsApp": return [k("Next Chat", word: "Next Chat")].compactMap { $0 }
        case "Notes": return [k("New Note")].compactMap { $0 }
        case "Calendar": return [k("Today")].compactMap { $0 }
        case "Messages": return [k("New Message", word: "New")].compactMap { $0 }
        case "Photos": return [k("Favorite")].compactMap { $0 }
        case "Video": return [k("Play or Pause", word: "Play")].compactMap { $0 }
        case "Claude": return [k("New", word: "New Chat")].compactMap { $0 }
        case _ where bar.controls.contains { $0.id == "Tabs" }: return [k("New Tab", 45)].compactMap { $0 }
        default: return []
        }
    }

    // --- bits ---
    private static func reads(_ bar: AppBar, _ k: String) -> Reading { bar.pool().first { $0.id == k }?.read?() ?? Reading() }
    // one of the bar's own keys, with its own icon
    private static func key(_ k: String, _ bar: AppBar, _ id: String, _ score: Double, _ says: String?, word: String? = nil) -> Move? {
        guard Habits.fine(k), let c = bar.pool().first(where: { $0.id == k }), c.kind == .button else { return nil }
        let on = c.read != nil && c.onIcon != nil && (word != nil || c.mode) ? c.read!().on : false
        return Move(id: k + (word ?? ""), word: word ?? c.name, icon: c.word == nil ? (on ? c.onIcon! : c.icon) : "", says: says ?? word ?? c.name, app: id, score: score, key: k) { c.run() }
    }
    // another app. a light press shows you, and puts you back
    private static func visit(_ to: String, _ says: String, _ score: Double, _ from: String) -> Move {
        let go = { (a: String) in DispatchQueue.main.async { if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: a) { NSWorkspace.shared.openApplication(at: u, configuration: .init()) } } }
        return Move(id: "to " + to, word: name(to) ?? "", icon: "", says: says, app: to, score: score, peek: { go(to) }, unpeek: { go(from) }) { go(to) }
    }
    static func name(_ id: String) -> String? {
        guard let n = NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.localizedName else { return nil }
        return n.replacingOccurrences(of: "Microsoft ", with: "").trimmingCharacters(in: CharacterSet(charactersIn: "\u{200E}\u{200F} "))
    }
    private static func get(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }

    // --- where you came from ---
    private static var here = "", arrived = (from: "", at: -999.0)
    static func moved(to id: String) {
        guard id != here, id != Bundle.main.bundleIdentifier else { return }
        noticeCopy(here)   // before you left
        if !here.isEmpty { Habits.went(here, id) }
        arrived = (here, now()); here = id
    }
}

extension AppBar {
    static let nextKey = "What's Next"
    static let next = Control(name: nextKey, icon: "sparkles", kind: .button, width: nextWidth, read: { Next.read() }, peek: .own, onApp: true)
}
