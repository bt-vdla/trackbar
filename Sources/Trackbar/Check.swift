import AppKit
import Carbon.HIToolbox
import SQLite3

// Trackbar --check: fake fingers through the real logic. no trackpad needed
enum Check {
    #if DEBUG
    // Trackbar --ask Excel [3]: what that bar hears from the real app, and picking the third one if it's got a list. doesn't press anything
    static func ask(_ name: String, pick: Int?) -> Bool {
        guard let b = AppBar.all.first(where: { $0.name.lowercased() == name.lowercased() }) else { return false }
        // waits for you to answer macOS, however long that takes
        var to = NSAppleEventDescriptor(bundleIdentifier: b.apps[0]).aeDesc!.pointee
        print("macOS says", AEDeterminePermissionToAutomateTarget(&to, typeWildCard, typeWildCard, true))
        for (n, src) in AppBar.asked where n == b.name && src.contains("return") {
            var err: NSDictionary?
            let r = NSAppleScript(source: src)!.executeAndReturnError(&err)
            print(err?[NSAppleScript.errorMessage] ?? r)
        }
        let t = now()
        func look() { for c in b.pool() where c.read != nil { let r = c.read!(); print(c.name, r.on ? "on" : "off", r.items.isEmpty ? r.title : "\(r.index + 1) of \(r.items)") } }
        look(); print("took \(Int((now() - t) * 1000)) ms")
        guard let pick, let c = b.controls.first(where: { $0.kind == .picker }), var r = c.read?(), r.items.indices.contains(pick - 1) else { return pick == nil }
        r.index = pick - 1; c.pick(r)
        Thread.sleep(forTimeInterval: 0.6)
        look()
        return c.read?().index == pick - 1
    }
    #endif

    static func run() -> Bool {
        var ok = true
        func expect(_ yes: Bool, _ what: String) { print(yes ? "ok  " : "FAIL", what); if !yes { ok = false } }
        func f(_ id: Int32, _ x: Float, _ y: Float, vx: Float = 0) -> Finger {
            Finger(id: id, pad: MTReadout(pos: MTPoint(x: x, y: y), vel: MTPoint(x: vx, y: 0)), size: 0.8)
        }
        expect(MemoryLayout<Finger>.stride == 96, "finger is 96 bytes")

        // --- who owns the touch ---
        var s = Strip()
        expect(s.frame([f(1, 0.5, 0.9)], at: 1) == .down(0.5), "landing in the strip starts a touch")
        expect(s.holdsMoves(1) && s.holdsClicks(1), "and holds the cursor and clicks")
        _ = s.frame([f(1, 0.5, 0.9), f(2, 0.4, 0.4, vx: 1)], at: 1.4)
        expect(s.holdsMoves(1.4) && s.holdsClicks(1.4), "once you're in, a second finger can't move the cursor")
        _ = s.frame([f(1, 0.6, 0.9), f(2, 0.4, 0.4)], at: 1.6)
        expect(!s.holdsMoves(2.4), "lets go if frames stop")
        s = Strip(); _ = s.frame([f(1, 0.5, 0.9)], at: 1)
        expect(s.frame([f(1, 0.5, 0.6)], at: 1.1) == .cancel && !s.holdsMoves(1.3), "dragging down out of the strip gives the cursor back")
        s = Strip(); _ = s.frame([f(1, 0.5, 0.9)], at: 1); _ = s.frame([f(1, 0.6, 0.88)], at: 1.1)
        expect(s.frame([f(1, 0.7, 0.4)], at: 1.6) != .cancel && s.holdsMoves(1.6), "sliding then drifting way below the strip keeps the cursor still")
        s = Strip(); _ = s.frame([f(1, 0.5, 0.9)], at: 1); _ = s.frame([f(1, 0.5, 0.9)], at: 2)
        expect(s.frame([f(1, 0.5, 0.6)], at: 2.1) == .cancel, "resting then dragging straight down is mousing")
        s = Strip(); s.open = true
        expect(s.frame([f(1, 0.5, 0.7)], at: 1) == .down(0.5) && s.holdsMoves(1), "landing a bit low counts while the bar's up")
        s = Strip(); s.open = true
        expect(s.frame([f(1, 0.4, 0.7), f(2, 0.6, 0.7)], at: 1) == nil, "but two fingers still scroll")
        s = Strip(); _ = s.frame([f(1, 0.5, 0.9)], at: 1); s.grabbed = true
        expect(s.frame([f(1, 0.5, 0.6)], at: 1.4) == .move(0.5), "unless you're holding a slider")
        s = Strip(); s.up = true; _ = s.frame([f(1, 0.5, 0.9)], at: 1); s.grabbed = true
        expect(s.frame([f(1, 0.5, 0.8)], at: 1.1) == .cancel && !s.holdsMoves(1.3), "but going straight down off the tabs is mousing")
        s = Strip(); s.open = true; _ = s.frame([f(1, 0.5, 0.9)], at: 1); s.grabbed = true
        expect(s.frame([f(1, 0.5, 0.9), f(2, 0.6, 0.7)], at: 1.05) == .cancel, "a scroll that lands on a slider is still a scroll")
        s = Strip(); _ = s.frame([f(3, 0.5, 0.6)], at: 1)
        expect(s.frame([f(3, 0.5, 0.95)], at: 1.1) == nil && !s.holdsMoves(1.1), "sliding up from below never triggers")
        s = Strip()
        expect(s.frame([f(4, 0.5, 0.95)], at: 1, typing: true) == nil, "ignored while typing")
        s = Strip(); _ = s.frame([f(1, 0.5, 0.9)], at: 1)
        expect(s.frame([], at: 1.1) == .up, "lifting ends it")

        // --- scrolling never wakes it ---
        s = Strip()
        expect(s.frame([f(1, 0.4, 0.9), f(2, 0.6, 0.92)], at: 1) == nil && !s.holdsClicks(1), "two fingers landing in the strip is a scroll")
        s = Strip(); _ = s.frame([f(1, 0.4, 0.9)], at: 1)
        expect(s.frame([f(1, 0.4, 0.9), f(2, 0.6, 0.7)], at: 1.05) == .cancel && !s.holdsClicks(1.05), "so is a second finger right behind the first")
        expect(s.frame([f(1, 0.4, 0.95)], at: 1.3) == nil, "and the one left over doesn't count")
        s = Strip(); _ = s.frame([f(2, 0.6, 0.7)], at: 1)
        expect(s.frame([f(1, 0.4, 0.9), f(2, 0.6, 0.7)], at: 1.05) == nil, "or the top finger landing second")
        s = Strip(); _ = s.frame([f(1, 0.4, 0.85)], at: 1)
        expect(s.frame([f(1, 0.41, 0.92)], at: 1.05) == .cancel, "or one that goes straight up")
        s = Strip(); _ = s.frame([f(9, 0.5, 0.02)], at: 1)
        expect(s.frame([f(9, 0.5, 0.02), f(1, 0.4, 0.9)], at: 2).map { if case .down = $0 { true } else { false } } == true, "a thumb parked at the bottom is fine")
        s = Strip(); _ = s.frame([f(1, 0.4, 0.9)], at: 1)
        expect(s.frame([f(1, 0.5, 0.91)], at: 1.05) != .cancel, "sliding sideways still works")

        // --- strip on the bottom edge ---
        s = Strip(); s.bottom = true
        expect(s.frame([f(1, 0.5, 0.05)], at: 1) == nil && !s.holdsClicks(1), "bottom: a thumb landing can still click")
        expect(s.frame([f(1, 0.5, 0.05)], at: 1.1) == nil, "bottom: a quick rest doesn't open it")
        expect(s.frame([f(1, 0.6, 0.05)], at: 1.15) != nil && s.holdsMoves(1.15) && s.holdsClicks(1.15), "bottom: sliding does, and holds the cursor")
        expect(s.frame([], at: 1.2) == .up && s.holdsMoves(1.25), "bottom: no cursor jump as you lift")
        s = Strip(); s.bottom = true; _ = s.frame([f(1, 0.5, 0.05)], at: 1); _ = s.frame([f(1, 0.5, 0.05)], at: 1.5)
        expect(s.frame([f(1, 0.5, 0.05), f(2, 0.5, 0.6, vx: 1)], at: 1.6) == .cancel && !s.holdsMoves(1.6), "bottom: resting your thumb while pointing works")
        s = Strip(); s.bottom = true; _ = s.frame([f(2, 0.5, 0.6)], at: 1)
        expect(s.frame([f(2, 0.5, 0.6), f(1, 0.5, 0.05)], at: 2) == nil && !s.holdsClicks(2), "bottom: thumb clicks while pointing go through")
        s = Strip(); s.bottom = true
        expect(s.frame([f(1, 0.5, 0.95)], at: 1) == nil && s.frame([f(1, 0.7, 0.95)], at: 1.5) == nil, "bottom: the top edge is just trackpad")
        s = Strip(); s.bottom = true; s.up = true
        expect({ if case .down = s.frame([f(1, 0.5, 0.05)], at: 1) { true } else { false } }() && s.holdsClicks(1), "bottom: tapping while it's open counts right away")

        // --- what the finger means --- button, slider, button
        let z = [Hand.Zone(range: 0.0...0.2, drags: false), Hand.Zone(range: 0.22...0.7, drags: true), Hand.Zone(range: 0.72...1, drags: false)]
        var h = Hand()
        expect(h.down(0.1, 0, shown: false, z).isEmpty && h.move(0.1, 0.05, z).isEmpty, "nothing before 80 ms")
        expect(h.move(0.1, 0.09, z) == [.show, .hover(0)], "resting shows the bar")
        expect(h.move(0.3, 0.12, z) == [.hover(1), .tick], "crossing an edge ticks once")
        expect(h.move(0.215, 0.14, z).isEmpty, "wobbling on the edge doesn't")
        _ = h.move(0.4, 0.2, z)
        expect(h.move(0.4, 0.39, z) == [.grab(1)], "pausing on a slider grabs it")
        expect(h.move(0.9, 0.5, z) == [.drag(1, 0.5)], "and it keeps the finger past its edge")
        expect(h.up(0.6, cancelled: false, z) == [.drop(1), .lift], "lifting drops it")
        h = Hand(); _ = h.down(0.1, 0, shown: false, z)
        expect(h.up(0.05, cancelled: false, z) == [.lift], "a tap you couldn't see does nothing")
        h = Hand(); _ = h.down(0.1, 0, shown: true, z)
        expect(h.up(0.1, cancelled: false, z) == [.press(0, tapped: true), .lift], "a tap on a visible button presses it")
        h = Hand(); _ = h.down(0.1, 0, shown: true, z)
        expect(h.press(z) == [.press(0, tapped: false)] && h.up(0.1, cancelled: false, z) == [.lift], "a hard press fires once, not twice")
        // slide to it, lift, tap roughly there
        h = Hand(); _ = h.down(0.8, 0, shown: false, z); _ = h.move(0.75, 0.1, z); _ = h.up(0.3, cancelled: false, z)
        expect(h.down(0.68, 0.6, shown: true, z) == [.show, .hover(2)] && h.move(0.675, 0.65, z).isEmpty && h.up(0.7, cancelled: false, z) == [.press(2, tapped: true), .lift], "a sloppy second tap still hits the one you were on")
        h = Hand()
        expect(h.down(0.4, 0, shown: true, z) == [.show, .hover(1), .grab(1)], "landing on a visible slider grabs it")

        h = Hand(); _ = h.down(0.4, 0, shown: true, z)
        expect(h.swap([z[0]]) == 0 && h.move(0.5, 0.1, [z[0]]).isEmpty && h.up(0.2, cancelled: false, [z[0]]) == [.lift], "switching apps mid-touch lets go cleanly")

        // --- thin keys and the control strip ---
        let e = AppBar.everywhere, vol = e.controls.firstIndex { $0.name == "Volume" }!, shut = e.zones(), wide = e.zones(open: vol)
        let next = shut[vol + 1].range.lowerBound + 0.02
        expect(Hand.zone(next, vol, shut) == vol + 1, "a little way into the next key and you're on it")
        expect(Hand.zone(next, vol, wide) == vol && Hand.zone(0.99, vol, wide) == vol && Hand.zone(0.72, vol, wide) == vol, "an open slider covers the whole strip")
        expect(Hand.zone(0.3, vol, wide)! < e.mine, "and sliding back to the app leaves it")
        var m = Model(); m.pose(e, ["Volume": Reading(value: 0.5)], x: 0, hover: nil, grabbed: nil)
        m.visible = true
        let mid = (shut[vol].range.lowerBound + shut[vol].range.upperBound) / 2
        m.handle(.down(mid), 10); m.handle(.move(mid), 10.05); m.handle(.move(mid), 10.3)
        expect(m.opened == vol && m.grabbed == vol, "touching volume opens it")
        m.handle(.move(mid + 0.05), 10.35)
        let line = (AppBar.stripWidth - 66) / AppBar.size.width
        expect(abs(m.readings["Volume"]!.value - (0.5 + 0.05 / line)) < 0.001, "and the knob goes as far as your finger")
        m.handle(.up, 10.4)
        expect(m.opened == vol && m.grabbed == nil, "it stays open when you lift")
        m.handle(.down(0.3), 10.5)
        expect(m.opened == nil, "until you go somewhere else")
        m.handle(.up, 10.6)
        let arrow = shut[e.mine].range.lowerBound + 0.005
        m.handle(.down(arrow), 11); m.handle(.up, 11.1)
        expect(m.bar.id == AppBar.more.id, "the arrow opens the whole control strip")
        m.handle(.down(m.zones[0].range.lowerBound + 0.01), 11.4); m.handle(.up, 11.5)
        expect(m.bar.id == e.id, "and the x closes it")

        // --- tabs ---
        let d = AppBar.dia, tabs = d.controls.firstIndex { $0.name == "Tabs" }!, tz = d.zones()[tabs].range
        // the middle of a tab, where it's drawn when another one's open
        let tw = (tz.upperBound - tz.lowerBound) * AppBar.size.width
        func tab(_ i: Int, open: Int, first: Int = 0, of n: Int = 20) -> Double {
            let t = AppBar.tabs(n, in: tw), step = t.rest + t.gap
            let at = Double(i - first) * step + (i > open ? t.wide - t.rest : 0) + (i == open ? t.wide : t.rest) / 2
            return tz.lowerBound + at / AppBar.size.width
        }
        expect([1, 2, 12, 20, 60, 300].allSatisfy { n in [0, n / 2, n - 1].allSatisfy { o in
            let show = AppBar.tabs(n, in: tw).show, a = AppBar.roll(0, open: o, show: show, of: n)
            return a <= o && o < a + show && (a..<a + show).allSatisfy { AppBar.tab(at: tab($0, open: o, first: a, of: n), in: tz, of: n, open: o, first: a) == $0 }
        } }, "your finger's on the tab it looks like it's on")
        expect([1, 2, 12, 20, 60, 300].allSatisfy { n in let t = AppBar.tabs(n, in: tw); return (n == 1 || t.rest >= 21) && t.wide >= 140 && t.wide + Double(t.show - 1) * (t.rest + t.gap) < tw + 0.001 }, "any number of tabs fits, and every icon's big enough to see")
        expect(AppBar.roll(0, open: 5, show: 12, of: 26) == 0 && AppBar.roll(0, open: 11, show: 12, of: 26) == 1 && AppBar.roll(9, open: 25, show: 12, of: 26) == 14 && AppBar.roll(9, open: 0, show: 12, of: 26) == 0 && AppBar.roll(3, open: 2, show: 5, of: 5) == 0, "and the rest roll in as you get to them")
        for b in Settings.shared.stock + [.more] {
            let fr = b.frames()
            for i in b.controls.indices where fr[i] != nil {
                let c = b.controls[i], items = ["Short", String(repeating: "a very long title ", count: 9), "Last"]
                for o in items.indices {
                    guard let t = AppBar.tip(i, b, frames: fr, c.kind == .picker ? [c.id: Reading(items: items, index: o)] : [:], first: 0, inset: 0) else { expect(c.kind == .song || c.word == c.name, "\(c.name) says what it is"); continue }
                    if t.name.isEmpty || t.x - t.width / 2 < -0.001 || t.x + t.width / 2 > AppBar.size.width + 0.001 { expect(false, "the name over \(c.name) in \(b.name) fits on screen") }
                }
            }
        }
        expect(true, "every key's name fits on screen")
        func start() { m = Model(); m.pose(d, ["Tabs": Reading(items: Array(repeating: "x", count: 20), index: 3)], x: 0, hover: nil, grabbed: nil) }
        var at: Int { m.readings["Tabs"]!.index }
        start()
        m.handle(.down(0.4), 20); m.handle(.move(0.4), 20.1); m.handle(.move(0.4), 20.4)
        expect(m.grabbed == tabs && at == 3, "resting on the tabs to look doesn't pick one")
        m.handle(.move(0.4 + 2 * (tz.upperBound - tz.lowerBound) / 20), 20.6)
        expect(at == 5, "sliding goes along from the one you've got open")
        m.handle(.move(0.4), 20.7)
        expect(at == 3, "and back again")
        m.handle(.up, 20.8); m.handle(.down(tab(6, open: 3)), 20.9)
        expect(at == 6, "tapping one you can see gets that one")
        m.handle(.cancel, 21)
        expect(m.grabbed == nil, "and a cancelled touch lets go of it")
        start(); m.visible = true; m.use(.finder); m.handle(.down(0.4), 30); m.use(.dia)
        m.readings["Tabs"] = Reading(items: Array(repeating: "x", count: 20), index: 3)
        m.handle(.move(0.4), 30.1); m.handle(.move(0.4), 30.5)
        expect(m.grabbed == tabs && at == 3, "tabs that turn up under your finger don't get picked either")
        m.letGo()
        func icon() -> Bool {   // the way chrome keeps them
            var db: OpaquePointer?
            let red = NSImage(size: NSSize(width: 4, height: 4), flipped: false) { NSColor.red.setFill(); $0.fill(); return true }
            guard let png = red.tiffRepresentation, sqlite3_open(":memory:", &db) == SQLITE_OK else { return false }
            defer { sqlite3_close(db) }
            let hex = png.map { String(format: "%02x", $0) }.joined()
            sqlite3_exec(db, """
            create table icon_mapping(page_url text, icon_id int); create table favicon_bitmaps(icon_id int, image_data blob, width int, last_updated int);
            insert into icon_mapping values('https://a.example/one', 1); insert into favicon_bitmaps values(1, x'\(hex)', 32, 0);
            """, nil, nil, nil)
            func has(_ u: String, _ exact: Bool) -> Bool { SiteIcon.read(db, u, exact) != nil }
            return has("https://a.example/one", true) && !has("https://a.example/two", true) && has("https://a.example/two?x='", false) && !has("https://a.example.org/", false) && !has("http://a.example/one", false) && !has("nope", false)
        }
        expect(icon(), "a tab gets its own icon, or one from the same site, and never another site's")
        let sp = AppBar.spotify, song = sp.controls.firstIndex { $0.name == "Song" }!, sx = sp.zones()[song].range.lowerBound + 0.1
        m = Model(); m.pose(sp, ["Song": Reading(value: 0.5, seconds: 200)], x: 0, hover: nil, grabbed: nil); m.visible = true
        m.handle(.down(sx), 40); m.handle(.move(sx + 0.005), 40.1)
        expect(m.grabbed == song && m.readings["Song"]!.value == 0.5, "resting on a song doesn't move it")
        m.handle(.move(sx + 0.05), 40.2)
        expect(m.readings["Song"]!.value > 0.6, "sliding does")
        m.letGo()
        expect(AppBar.site("https://www.example.com/a?b=c") == "example.com" && AppBar.site("") == "" && AppBar.site("about:blank") == "", "only the site's name is kept")

        // --- keyboards ---
        func board(_ id: String) -> TISInputSource? { (TISCreateInputSourceList([kTISPropertyInputSourceID as String: "com.apple.keylayout." + id] as CFDictionary, true)?.takeRetainedValue() as? [TISInputSource])?.first }
        // back and forward need [ and ], and you can't just type those everywhere. on the turkish one the usual keys are quit and close
        for id in ["US", "Spanish-ISO", "Swedish-Pro", "French", "German"] { if let b = board(id) { let k = Do.layout(b, cmd: true); expect(k["="] != nil && k["-"] != nil, "zoom works on a \(id) keyboard") } }
        for (id, l, r) in [("German", 41, 39), ("French", 33, 30), ("Spanish-ISO", 41, 39), ("Turkish-Standard", 14, 15)] {
            guard let b = board(id) else { continue }
            let k = Do.layout(b, cmd: true)
            expect(k["["].map { Int($0.code) } == l && k["]"].map { Int($0.code) } == r, "back and forward on a \(id) keyboard")
        }
        for (id, want) in [("US", ["y": 16, "z": 6, "a": 0, "[": 33]), ("German", ["y": 6, "z": 16]), ("French", ["a": 12, "z": 13]), ("Dvorak", ["r": 31, "n": 37])] as [(String, [Character: CGKeyCode])] {
            guard let b = board(id) else { print("skip \(id) keyboard, it isn't here"); continue }
            let k = Do.layout(b, cmd: true)
            expect(want.allSatisfy { k[$0.key]?.code == $0.value }, "\(id) keyboard gets the right keys")
            if id == "US" { expect(Do.us.allSatisfy { k[$0.key]?.code == $0.value } && Do.layout(b, cmd: false)["%"]! == (23, true), "and the spare list agrees with it") }
        }

        // --- right after you lift ---
        h = Hand(); _ = h.down(0.69, 0, shown: true, z); _ = h.up(1, cancelled: false, z)
        expect(h.down(0.74, 1.5, shown: true, z) == [.show, .hover(2)] && h.up(1.6, cancelled: false, z) == [.press(2, tapped: true), .lift], "a tap next to the slider you just used is that key")
        h = Hand(); _ = h.down(0.1, 0, shown: true, z); _ = h.swap(z)
        expect(h.up(0.1, cancelled: false, z) == [.lift], "a new bar under your finger isn't a tap on it")

        // --- bars ---
        for b in AppBar.all + [.more] {
            let zs = b.zones()
            let tidy = zip(zs, zs.dropFirst()).allSatisfy { $0.range.upperBound < $1.range.lowerBound } && zs[0].range.lowerBound >= 0 && zs.last!.range.upperBound <= 1.000001
            let min = zs.map { $0.width * AppBar.size.width }.min()!, app = b.zones()[b.mine - 1].range.upperBound * AppBar.size.width
            expect(tidy && min >= 28 && (b.mine == b.controls.count || app <= 684) && Set(b.controls.map(\.id)).count == b.controls.count, "\(b.name) bar fits, smallest control \(Int(min)) pt")
            let icons = b.controls.flatMap { [$0.word == nil ? $0.icon : nil, $0.onIcon].compactMap { $0 } }
            let missing = icons.filter { !["sun", "sun.small", "sun.full", "volume"].contains($0) && NSImage(named: $0) == nil && NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil }
            expect(missing.isEmpty, "\(b.name) bar has all its icons \(missing)")
        }
        // --- your own versions of them ---
        expect(AppBar.all.allSatisfy { b in b.arranged(Layout(keys: b.controls[..<b.mine].map(\.id))).controls.map { "\($0.id) \($0.joined) \($0.width)" } == b.controls.map { "\($0.id) \($0.joined) \($0.width)" } }, "a bar you haven't really changed is the same bar")
        let f1 = AppBar.finder.arranged(Layout(keys: ["List", "Icons", "Back", "nonsense", "Gallery", "Lock Screen"]))
        expect(f1.controls[..<f1.mine].map { "\($0.name)\($0.joined ? "+" : "")" } == ["List", "Icons+", "Back", "Gallery", "Lock Screen"], "moving keys around keeps pieces together, and skips keys that are gone")
        let mineKey = OwnKey(name: "Back", icon: "", code: 1, flags: 0, shows: "S"), two = AppBar.finder.arranged(Layout(keys: ["Back", mineKey.id], own: [mineKey]))
        expect(two.mine == 2 && Set(two.controls.map(\.id)).count == two.controls.count, "your own key can share a name with another one")
        let full = AppBar.dia.arranged(Layout(keys: AppBar.dia.controls[..<AppBar.dia.mine].map(\.id) + ["Copy", "Paste"])), fz = full.zones()
        expect(fz[0].range.lowerBound >= -0.000001 && fz[full.mine - 1].range.upperBound * AppBar.size.width < 684.001, "adding keys squeezes the tabs, not the control strip")
        expect(AppBar.finder.arranged(Layout(keys: [])).zones().count == AppBar.strip.count, "an empty bar's just the control strip")
        // your own emoji
        for b in [AppBar.whatsapp, .messages, .claude] {
            let new = [OwnKey("🦄"), OwnKey("🇮🇳")], was = b.controls[..<b.mine].map(\.id)
            let old = b.controls[..<b.mine].firstIndex { $0.isEmoji }, on = old.map { i in was.enumerated().map { $0 == i ? new[0].id : $0 == i + 1 ? new[1].id : $1 } } ?? new.map(\.id)
            let a = b.arranged(Layout(keys: on, own: new)), i = old ?? 0
            expect(a.controls[i].word == "🦄" && a.controls[i + 1].word == "🇮🇳" && a.controls[i + 1].name == "India" && (old == nil || zip(a.controls, b.controls).allSatisfy { $0.width == $1.width && $0.joined == $1.joined }),
                   "swapping an emoji on the \(b.name) bar leaves the rest alone")
        }
        expect("🔥❤️👍🏽👨‍👩‍👧🇮🇳1️⃣".allSatisfy(\.isEmoji) && !"1#a©÷±%C".contains(where: \.isEmoji), "emoji are emoji and numbers aren't")
        let before = #"{"keys":["Pin","x"],"own":[{"id":"x","name":"Hi","icon":"","code":1,"flags":0,"shows":"S"}]}"#
        expect((try? JSONDecoder().decode(Layout.self, from: Data(before.utf8)))?.own.first?.name == "Hi", "bars you changed before emoji still open")
        // splitting up a pair on a full bar, and giving a key a long name
        let whole = AppBar.claude.controls[..<AppBar.claude.mine].map(\.id) + ["Undo", "Redo"], long = OwnKey(name: "Toggle Developer Tools", code: 1, shows: "S")
        for (b, l) in [(AppBar.claude, Layout(keys: ["Back", "Redo"] + whole.filter { !["Back", "Redo"].contains($0) })), (.finder, Layout(keys: AppBar.finder.controls[..<AppBar.finder.mine].map(\.id) + ["Spotlight", long.id], own: [long]))] {
            let a = b.arranged(l), zs = a.zones()
            expect(a.mine == l.keys?.count && zs[0].range.lowerBound > -0.0001 && zs[a.mine - 1].range.upperBound * AppBar.size.width < 684.01, "a full \(b.name) bar never spills over")
        }
        for b in [AppBar.finder, .whatsapp, .claude, .outlook] {
            var on = b.controls[..<b.mine].map(\.id)
            for c in b.pool() where !on.contains(c.id) && b.arranged(Layout(keys: on + [c.id])).roomy { on.append(c.id) }
            let a = b.arranged(Layout(keys: on))
            expect(a.controls[..<a.mine].map(\.width).min()! >= 44 && b.pool().count > on.count, "a full \(b.name) bar says no to more, \(on.count) keys")
        }
        let kept = ["Finder": Layout(keys: ["Back"], own: [mineKey])]
        expect((try? JSONDecoder().decode([String: Layout].self, from: JSONEncoder().encode(kept))) == kept, "and it's still there next time")
        for b in AppBar.all {
            expect((b.controls[..<b.mine] + b.extras).allSatisfy { c in b.pool().contains { $0.id == c.id } }, "\(b.name) can show all its keys")
            let p = b.pool(), bad = p.flatMap { [$0.word == nil ? $0.icon : nil, $0.onIcon].compactMap { $0 } }.filter { !["sun", "sun.small", "sun.full", "volume"].contains($0) && NSImage(named: $0) == nil && NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil }
            if !bad.isEmpty || Set(p.map(\.id)).count != p.count { expect(false, "\(b.name) has spare keys with no icon, or the same one twice \(bad)") }
        }
        // --- icons keep up ---
        expect([0, 0.004, 0.1, 0.5, 0.9].map { Glyph.speaker(($0, false)) } == ["speaker.slash.fill", "speaker.slash.fill", "speaker.wave.1.fill", "speaker.wave.2.fill", "speaker.wave.3.fill"]
               && Glyph.speaker((0.9, true)) == "speaker.slash.fill", "the speaker has as many waves as it's loud, and none when it's muted")
        do {
            let m = Model(), b = AppBar.everywhere, v = b.controls.firstIndex { $0.id == "Volume" }!, k = b.controls.firstIndex { $0.id == "Mute" }!, z = b.zones()
            m.pose(b, ["Volume": Reading(value: 0.5)], x: 0, hover: nil, grabbed: nil); m.visible = true
            m.handle(.down(z[k].range.lowerBound + 0.01), 1); m.handle(.up, 1.05)
            expect(m.readings["Mute"]?.on == true && m.readings["Volume"]?.hushed == true, "muting shows on both keys right away")
            m.handle(.down(z[k].range.lowerBound + 0.01), 2); m.handle(.up, 2.05)
            expect(m.readings["Mute"]?.on == false && m.readings["Volume"]?.hushed == false, "and so does unmuting")
            m.pose(b, ["Volume": Reading(value: 0.5, hushed: true), "Mute": Reading(on: true)], x: 0.9, hover: v, grabbed: v); m.visible = true
            m.handle(.down(0.97), 5)
            for i in 0...40 { m.handle(.move(0.97 - Double(i) * 0.002), 5.1 + Double(i) * 0.03) }
            expect(m.grabbed == v && m.readings["Volume"]?.hushed == false && m.readings["Mute"]?.on == false, "sliding the volume unmutes it")
            for i in 0...60 { m.handle(.move(0.89 - Double(i) * 0.008), 7 + Double(i) * 0.03) }
            expect(m.readings["Volume"]?.value == 0 && m.readings["Mute"]?.on == true, "all the way down counts as muted")
        }
        // --- pressing a bit harder ---
        do {
            let b = AppBar.everywhere, v = b.controls.firstIndex { $0.id == "Volume" }!, z = b.zones(), x = (z[v].range.lowerBound + z[v].range.upperBound) / 2
            func rest(_ push: Bool?, _ upTo: Double = 1) -> Int? {
                var h = Hand(); _ = h.down(x, 0, shown: true, z)
                for t in stride(from: 0.01, through: upTo, by: 0.01) { _ = h.move(x, t, push: push, z) }
                return h.grabbed
            }
            expect(rest(false) == nil, "resting on volume doesn't open it")
            expect(rest(true) == v && rest(true, 0.04) == nil, "pressing a bit harder does, once you've stopped")
            expect(rest(nil) == v, "a trackpad that can't tell goes by resting")
            var h = Hand(); _ = h.down(x, 0, shown: true, z)
            expect(h.press(z) == [.grab(v)], "and a click always works")
            h = Hand(); _ = h.down(0.7, 0, shown: true, z)
            var grabbed = false
            for i in 1...60 { if h.move(0.7 + Double(i) * 0.005, Double(i) * 0.0083, push: true, z).contains(where: { if case .grab = $0 { true } else { false } }) { grabbed = true } }
            expect(!grabbed, "sliding across them with a heavy hand doesn't")
            let w = b.zones(open: v); h = Hand()
            expect(h.down(0.8, 0, shown: true, w).contains(.grab(v)), "once it's open you just touch it")
        }
        let deaf = (AppBar.all + [.more]).flatMap { b in b.controls.filter { $0.level && $0.read == nil }.map { "\(b.name) \($0.name)" } }
        expect(deaf.isEmpty, "every icon that follows a level can hear it \(deaf)")
        expect([.maskCommand, [.maskCommand, .maskShift], [.maskCommand, .maskAlternate], .maskControl].map(Ticks.mods) == [0, 1, 2, 12], "we write shortcuts down the way menus do")
        let mic = { Buttons.state($0, on: ["Unmute mic", "Unmute"], off: ["Mute mic", "Mute"]) }
        expect(mic("Unmute mic (⌘⇧M)") == true && mic("Mute mic") == false && mic("Muted chats") == nil && mic("Leave") == nil, "we can tell muted from not by the button")
        expect(Buttons.starts("Chat 3 unread", "Chat") && !Buttons.starts("Chatty", "Chat"), "a number after the name doesn't throw it off")
        expect(["$#,##0.00", "0%", "#,##0.00", "d-mmm-yy", "General"].map(AppBar.kind) == [.currency, .percent, .number, .date, .other], "we can tell money from percent")
        // one tap on leave only asks. hanging up takes the second one, and we're not doing that here
        let leave = AppBar.teams.controls.first { $0.name == "Leave" }!
        expect(leave.read!().on == false, "leave starts out calm")
        leave.run()
        expect(leave.word(leave.read!()) == "Leave?" && leave.name(leave.read!()) == "Leave?", "one tap on leave asks first")
        // calls. never touches your real mic
        expect(!Call.callers([("net.whatsapp.WhatsApp", true, true)]).isEmpty && !Call.callers([("com.microsoft.teams2", false, true), ("com.microsoft.teams2.modulehost", true, false)]).isEmpty, "mic and speakers at once is a call")
        expect(Call.callers([("com.apple.assistantd", true, false), ("com.spotify.client", false, true), ("", true, false), ("", false, true)]).isEmpty && Call.callers([]).isEmpty, "talking to siri over music isn't")
        let teams = Call.callers([("com.microsoft.teams2", true, true), ("com.openoats.app", true, false)])
        expect(Call.callers([("com.microsoft.teams2.modulehost", true, false)], before: teams) == teams, "it's still a call when they go quiet")
        expect(Call.callers([("com.openoats.app", true, false)], before: teams).isEmpty, "and it's over when only the recorder's left")
        expect(Call.next([true], gone: 0) == .wait, "muted stays muted")
        expect(Call.next([], gone: 10) == .wait && Call.next([], gone: 11) == .free, "changing rooms doesn't unmute you, hanging up does")
        expect(Call.next([true, false], gone: 0) == .hush, "switch mics and you're still muted")
        let sure = Call.says([(true, true)], wanted: true), oops = Call.says([(true, true), (false, false)], wanted: true), between = Call.says([], wanted: true), idle = Call.says([], wanted: false)
        expect(sure == (true, true) && oops == (false, false) && between == (true, true) && idle == (false, false), "it never says muted if one of your mics can't be")
        expect(Call.says([(true, false)], app: true, wanted: false) == (true, true) && Call.says([(true, false)], app: false, wanted: false) == (true, false), "whatsapp says you're muted? then you are")
        expect(Call.says([(false, false)], app: false, wanted: true) == (true, false) && Call.says([(true, true)], app: false, wanted: true) == (true, true), "and if it doesn't, it's down to the mic")
        // your mic's key. it squeezes in with the ones on the right
        do {
            let w = AppBar.word, end = { (b: AppBar) in b.controls[b.mine...].map(\.id) }, still = { (b: AppBar) in b.zones()[...w.mine].map(\.range) == w.zones()[...w.mine].map(\.range) && abs(b.zones().last!.range.upperBound - 1) < 0.0001 }
            let ringing = w.calling(true), g = w.geared(true), both = g.calling(true)
            expect(end(w) == ["More", "Brightness", "Volume", "Mute"], "nothing on the right you didn't ask for")
            expect(end(ringing) == end(w) + ["Mute Me"] && end(g) == end(w) + [AppBar.gear.id] && end(both) == end(w) + ["Mute Me", AppBar.gear.id], "your mic's on the end during a call, and settings after that if you want it")
            expect([w, ringing, g, both].allSatisfy(still), "and your app's keys don't move for any of it")
            expect(end(ringing.calling(false)) == end(w) && end(both.calling(false)) == end(g) && ringing.calling(false).zones().map(\.range) == w.zones().map(\.range) && end(ringing.calling(true)) == end(ringing), "and it's all back once you hang up")
            let whole = AppBar.more.calling(true)
            expect(whole.controls.last?.id == AppBar.mic.id && whole.mine == whole.controls.count && whole.zones().allSatisfy { $0.range.lowerBound >= 0 && $0.range.upperBound <= 1 } && whole.calling(false).controls.map(\.id) == AppBar.more.controls.map(\.id) && AppBar.more.geared(true).controls.count == AppBar.more.controls.count, "same on the full width one")
            // someone calls, or hangs up, while your finger's on it
            let c = Model(); c.pose(w, [:], x: 0, hover: nil, grabbed: nil); c.visible = true
            c.call(true, muted: false)
            expect(end(c.bar) == end(ringing) && c.zones.map(\.range) == ringing.zones().map(\.range), "someone's calling, and your finger knows where the new key is")
            c.handle(.down(0.99), 20)
            expect(c.hover == ringing.controls.count - 1, "and that's the one on the end")
            c.call(false, muted: false)
            expect(end(c.bar) == end(ringing) && c.hover == ringing.controls.count - 1, "they hung up, but nothing moves under your finger")
            c.handle(.up, 20.6)
            expect(end(c.bar) == end(ringing), "or before it's gone, so a late tap can't hit the one next to it")
            c.visible = false; c.handle(.down(0.5), 25); c.handle(.up, 25.02); c.visible = true
            expect(end(c.bar) == end(w) && c.zones.map(\.range) == w.zones().map(\.range), "next time you reach for it, it's gone")
            for (b, name) in [(w, "Mute"), (g, "Mute"), (g, AppBar.gear.id), (AppBar.more, "Louder"), (AppBar.more, "Mute")] {
                let i = b.controls.firstIndex { $0.id == name }!, r = b.zones()[i].range
                for k in 0...10 {
                    let x = r.lowerBound + (r.upperBound - r.lowerBound) * Double(k) / 10.001, during = k % 2 == 0
                    let m = Model(); m.pose(b, [:], x: 0, hover: nil, grabbed: nil); m.visible = true
                    m.handle(.down(x), 40); if during { m.call(true, muted: false) }; m.handle(.up, 40.1); if !during { m.call(true, muted: false) }
                    m.handle(.down(x), 40.4); m.handle(.up, 40.5)
                    if m.pulses[name] != 2 || m.pulses[AppBar.mic.id] != nil || m.zones.map(\.range) != m.bar.zones().map(\.range) { expect(false, "tapping \(name) twice while someone calls is still \(name), at \(k)") }
                }
            }
            expect(true, "tap the same key again as a call comes in, and it's still that key")
            let v = w.controls.firstIndex { $0.id == "Volume" }!
            let vx = w.zones()[v].range.lowerBound + 0.01
            c.handle(.down(vx), 30); c.handle(.move(vx), 30.02); c.handle(.move(vx), 30.1, force: 150); c.handle(.up, 30.2); c.call(true, muted: true)
            expect(c.opened == v && c.zones.map(\.range) == ringing.zones(open: v).map(\.range) && c.readings[AppBar.mic.id]?.on == true, "a slider you left open stays open when someone calls")
        }
        // reads the app's own dictionary, doesn't talk to it
        for (name, src) in AppBar.asked {
            guard AppBar.all.first(where: { $0.name == name })?.url != nil else { print("skip \(name)'s script, it isn't here"); continue }
            var err: NSDictionary?
            expect(NSAppleScript(source: src)!.compileAndReturnError(&err), "\(name) understands us \(err?[NSAppleScript.errorMessage] ?? "")")
        }
        expect(AppBar.for("com.spotify.client", off: [])?.id == "Spotify" && AppBar.for("x.y", off: [])?.id == "Everywhere" && AppBar.for("com.spotify.client", off: ["Spotify"]) == nil, "right bar for the app")
        // a script never gets to be the one asking, it'd give up and take the question with it
        expect(Permissions.state(noErr) == .on && Permissions.state(-1743) == .off && Permissions.state(-1744) == .ask && Permissions.state(-600) == .closed, "we know a yes from a no from not asked yet")
        expect(Do.script("com.example.nope", "return 1").0 == nil, "no yes, no script")
        let listed = Set(Permissions.bars.map(\.name))
        expect(AppBar.asked.allSatisfy { listed.contains($0.0) }, "every app we ask things is on the permissions page")
        // the welcome turns its own pages until it needs you
        let hi = Welcome(Model())
        hi.fake.visible = true; hi.go(.apps); RunLoop.main.run(until: Date() + 0.05)
        expect(hi.fake.visible, "turning the page while the bar's up doesn't lose it")
        // rest on volume and slide it, which never leaves the one key
        hi.live.posed = true; hi.go(.play); hi.live.pose(.everywhere, Shot.sample, x: 0, hover: nil, grabbed: nil)
        for i in 0...30 {
            hi.live.handle(i == 0 ? .down(0.82) : .move(0.82 - Double(max(i - 15, 0)) * 0.01), 100 + Double(i) * 0.03)
            i == 0 ? hi.touched(true) : hi.moved()
            if i == 14 { expect(hi.rested && !hi.slid, "resting isn't sliding") }
        }
        hi.live.handle(.up, 101); hi.touched(false)
        expect(hi.slid && hi.lifted, "sliding the volume counts as having a go")
        hi.go(.hello)
        hi.playing = true
        var seen = [hi.step]
        for _ in 0..<2000 where hi.playing { hi.fill(1.0 / 30); if hi.step != seen.last { seen.append(hi.step) } }
        expect(seen == [.hello, .apps, .look, .access] && !hi.playing && hi.progress == 0, "the welcome plays itself up to the switch")
        // appkit falls over anywhere but the main thread
        let was = Settings.shared.changed
        var main: Bool?
        hi.go(.hello); hi.playing = true; hi.progress = 0.99
        Settings.shared.changed = { main = Thread.isMainThread }
        Task { await hi.run() }
        RunLoop.main.run(until: Date() + 0.4)
        Settings.shared.changed = was
        expect(main == true && hi.step == .apps, "and turns them on the main thread")
        hi.playing = false; hi.go(.access)
        hi.turn(1)
        expect(hi.step == .access, "and there's no skipping the switch")
        hi.turn(-1)
        expect(hi.step == .look && !hi.forward, "but you can go back")
        print(String(format: "this mac: volume %.2f, muted %@, brightness %.2f", Do.volume, Do.muted ? "yes" : "no", Do.brightness))
        return ok
    }
}
