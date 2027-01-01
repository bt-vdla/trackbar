import AppKit

// what a control shows right now. read off the main thread
struct Reading: Equatable {
    var value = 0.0            // 0...1 for sliders
    var on = false             // swaps in the second icon, or lights the key if there isn't one
    var lit = false            // on, but it's already showing its second icon for something else
    var hushed = false         // the volume, while you're muted
    var title = ""
    var by = ""                // artist
    var cover: Cover?
    var items: [String] = []   // for the picker
    var sites: [String] = []   // where each one's from
    var icons: [SiteIcon?] = []
    var ids: [String] = []     // and what the app calls it, if it has a name for it
    var index = 0
    var seconds = 0.0          // song length
    var fill: UInt32?          // the smart key's color, it goes by the app
    var icon = ""              // and its icon
    var home = ""              // the app it's about, if that's not the one you're in
    var careful = false        // can't be taken back, so it wants a proper press
}

struct Control: Identifiable {
    enum Kind: Equatable {
        case button
        case slider(notches: Int)
        case song                    // slider that only commits when you let go
        case jog(every: Double)      // endless wheel. one step per this much of the strip
        case picker                  // slide, let go to pick
    }
    var name: String
    var icon: String             // an sf symbol, or one of apple's own touch bar icons (NSImage.touchBar...)
    var onIcon: String?
    var kind: Kind
    var width: Double            // in points. the bar's 1004 wide and an app gets 684 of it
    var read: (() -> Reading)?
    var run: () -> Void = {}
    var write: (Double) -> Void = { _ in }
    var step: (Int) -> Void = { _ in }
    var pick: (Reading) -> Void = { _ in }
    var word: String?            // shown instead of the icon
    var onName: String?          // what it turns into while it's on. with no second icon, the key just says it
    var fill: UInt32?            // key color, if it isn't grey
    var onFill: UInt32?          // and while it's on
    var mode = false             // turns into another key altogether. only the app knows when, so we don't guess
    var joined = false           // same key as the one before, with a seam between
    var level = false            // the icon goes up and down with it, like the volume's waves
    var lights = false           // lights up while it's on, even with a second icon
    var firm = false             // wants a push before it moves, like the volume. resting on it's only looking
    var opens: Double?           // looks like a key until you hold it, then it's a slider this wide
    var oneOf: String?           // only one of the ones with the same name here is lit at a time
    var peek: Peek.Back?         // a light press shows you, and this is how it goes back
    var tries: ((Int) -> Bool)?  // a wheel that can run out. false = that's the end
    var onApp = false            // sits in the strip, but talks to the app you're in
    var flips = false            // opens or closes the whole control strip
    var deep: (() -> [Control])? // press harder, or keep pressing, and it unfolds into these
    var ready: () -> Void = {}   // what has to happen when it does
    var careful = false          // everyone's going to see it, so a tap's not enough
    var label: String?           // goes next to the icon
    var shuts = false            // the last thing you'd do in there, so it folds back up after
    var own: String?             // one you made yourself. two of those can have the same name
    var id: String { own ?? name }
    var drags: Bool { kind != .button }
    func name(_ r: Reading?) -> String {
        if level, let r { return r.hushed ? "\(name) Muted" : "\(name) \(Int((r.value * 100).rounded()))%" }
        if id == AppBar.lastApp, let n = r?.items.last { return "Back to \(n)" }
        if let r, tries != nil || id == AppBar.nextKey, !r.title.isEmpty { return id == AppBar.nextKey ? r.by : r.title }
        return r?.on == true ? onName ?? name : name
    }
    func word(_ r: Reading?) -> String? { r?.on == true && onIcon == nil ? onName ?? word : word }
    func fill(_ r: Reading?) -> UInt32? { r?.fill ?? (r?.on == true ? onFill ?? fill : fill) }
    var isEmoji: Bool { word?.count == 1 && word?.first?.isEmoji == true }
    // room either side of a slider's line. the finger uses it too, so the knob keeps up with you
    var ends: (left: Double, right: Double) { kind == .song ? (204, 76) : (44, 22) }
    // the wide ones can give up some room for other keys
    var least: Double {
        switch kind {
        case .button: own == nil ? width : min(width, 60)   // yours can be called anything
        case .song: 380
        case .picker: 230
        case .slider, .jog: min(width, 150)
        }
    }

    static func button(_ name: String, _ icon: String, onIcon: String? = nil, width: Double = 60, isOn: (() -> Bool)? = nil, _ run: @escaping () -> Void) -> Control {
        Control(name: name, icon: icon, onIcon: onIcon, kind: .button, width: width, read: isOn.map { f in { Reading(on: f()) } }, run: run)
    }
    static func word(_ name: String, _ word: String, width: Double = 72, fill: UInt32? = nil, _ run: @escaping () -> Void) -> Control {
        Control(name: name, icon: "", kind: .button, width: width, run: run, word: word, fill: fill)
    }
    static func slider(_ name: String, _ icon: String, notches: Int = 16, width: Double = 200, get: @escaping () -> Double, set: @escaping (Double) -> Void) -> Control {
        Control(name: name, icon: icon, kind: .slider(notches: notches), width: width, read: { Reading(value: get()) }, write: set)
    }
    static func song(_ name: String, get: @escaping () -> Reading, set: @escaping (Double) -> Void) -> Control {
        Control(name: name, icon: "music.note", kind: .song, width: 470, read: get, write: set, firm: true)   // or you'd skip around every time you slid past
    }
    static func jog(_ name: String, _ icon: String, every: Double = 0.03, width: Double = 300, _ step: @escaping (Int) -> Void) -> Control {
        Control(name: name, icon: icon, kind: .jog(every: every), width: width, step: step)
    }
    static func picker(_ name: String, width: Double = 470, get: @escaping () -> Reading, pick: @escaping (Reading) -> Void) -> Control {
        Control(name: name, icon: "square.on.square", kind: .picker, width: width, read: get, pick: pick, peek: .pick)
    }

    static func wide(_ word: String) -> Double { (word as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 15)]).width.rounded(.up) + 24 }
    func with(_ change: (inout Control) -> Void) -> Control { var c = self; change(&c); return c }
    var join: Control { with { $0.joined = true } }
    var choice: Control { choice("") }
    func choice(_ group: String) -> Control { with { $0.oneOf = group } }
}

// one bar for one app (or a few), with the control strip on the end like the real thing
struct AppBar: Identifiable {
    var name: String
    var apps: [String]          // bundle ids
    var controls: [Control]     // the app's, then the control strip's
    let mine: Int               // how many of those are the app's
    let roomy: Bool             // they fit without squeezing
    var extras: [Control]       // more keys you can put on it
    var edit = 0                // goes up when you change it
    let id: String

    init(name: String, apps: [String], id: String? = nil, controls: [Control], extras: [Control] = [], strip: [Control] = AppBar.strip) {
        self.name = name; self.apps = apps; self.id = id ?? name; self.extras = extras; mine = controls.count; roomy = strip.isEmpty || AppBar.fits(controls)
        self.controls = AppBar.fit(controls, in: strip.isEmpty ? AppBar.short : AppBar.room) + (strip.isEmpty ? [] : [AppBar.next]) + strip
    }

    // add yours here. anything not listed gets the everywhere bar
    static let all: [AppBar] = [.everywhere, .dia, .whatsapp, .claude, .outlook, .teams, .word, .powerpoint, .excel, .finder, .music, .spotify, .mail, .messages, .notes, .calendar, .photos, .maps, .calculator, .figma, .video, .chrome, .safari, .arc]

    // nil = switched off for this app, the strip's just trackpad again
    static func `for`(_ app: String?, in bars: [AppBar] = all, off: Set<String>) -> AppBar? {
        guard let b = bars.first(where: { $0.apps.contains(app ?? "") }) ?? bars.first else { return nil }
        return off.contains(b.id) ? nil : b
    }

    // --- where every key sits, in points. measured off apple's own bar. the drawing and the finger both use this ---
    static let short = 1004.0, nextWidth = 116.0
    static var smart = true   // the smart key gets its own spot between your app and the strip, so nothing else has to move for it
    static var size: CGSize { CGSize(width: short + (smart ? nextWidth + stripGap : 0), height: 30) }
    static let gap = 8.0, seam = 2.5, stripWidth = 304.0, stripGap = 16.0, room = 684.0
    static let gone = Hand.Zone(range: 2...2, drags: false)   // off the end, so no finger's ever nearest to it

    private static func steps(_ cs: [Control]) -> [Double] { cs.enumerated().map { i, c in i == 0 ? 0 : c.joined ? seam : gap } }
    // too many keys? the wide ones shrink
    static func fit(_ cs: [Control], in room: Double) -> [Control] {
        let over = cs.reduce(0) { $0 + $1.width } + steps(cs).reduce(0, +) - room, slack = cs.reduce(0) { $0 + $1.width - $1.least }
        guard over > 0 else { return cs }
        guard slack < over else { return cs.map { c in c.with { $0.width -= (c.width - c.least) * over / slack } } }
        // splitting up a pair makes a gap, so a full bar can end up a few points over. take a bit off everything
        let least = cs.reduce(0) { $0 + $1.least }, k = (least - over + slack) / least
        return cs.map { c in c.with { $0.width = c.least * k } }
    }
    static func fits(_ cs: [Control]) -> Bool { cs.reduce(0) { $0 + $1.least } + steps(cs).reduce(0, +) <= room }

    // open = the control strip key that's a slider right now. it covers the others
    func frames(open: Int? = nil) -> [(x: Double, width: Double)?] {
        func lay(_ cs: ArraySlice<Control>, _ from: Double, _ room: Double) -> [(x: Double, width: Double)?] {
            let steps = AppBar.steps(Array(cs))
            var x = from + (room - cs.reduce(0) { $0 + $1.width } - steps.reduce(0, +)) / 2
            return zip(cs, steps).map { c, s in x += s; defer { x += c.width }; return (x, c.width) }
        }
        let all = AppBar.size.width, right = all - AppBar.stripWidth
        let app = lay(controls[..<mine], 0, mine == controls.count ? all : AppBar.room) + (tail > mine ? [(AppBar.room + AppBar.stripGap, AppBar.nextWidth)] : [])
        guard let open, let w = controls[open].opens else { return app + lay(controls[tail...], right, AppBar.stripWidth) }
        // a long list of apps needs more than the strip. it covers whatever's in the way
        return app.map { f in f.flatMap { $0.x + $0.width > all - w ? nil : $0 } } + (tail..<controls.count).map { $0 == open ? (all - w, w) : nil }
    }

    func zones(open: Int? = nil) -> [Hand.Zone] {
        let w = AppBar.size.width
        return zip(controls, frames(open: open)).enumerated().map { i, p in
            guard let f = p.1 else { return AppBar.gone }
            // the little arrow's too thin to land on, so it gets the space next to it as well
            let extra = i == tail && open == nil && p.0.flips ? AppBar.stripGap - 2 : 0
            return Hand.Zone(range: (f.x - extra) / w ... (f.x + f.width) / w, drags: p.0.drags, firm: p.0.firm || p.0.opens != nil && open == nil, peeks: p.0.peek != nil, taps: p.0.id == AppBar.lastApp)
        }
    }

    // where the strip starts. the smart key's just before it
    var tail: Int { controls.indices.contains(mine) && controls[mine].id == AppBar.nextKey ? mine + 1 : mine }

    // the first of its apps you've got
    var url: URL? { apps.lazy.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first }

    // the open tab's wide enough to read, and the others are as wide as their icon. if you've got too many for that you see some of them,
    // and the rest roll in as you slide
    static func tabs(_ n: Int, in width: Double) -> (show: Int, gap: Double, wide: Double, rest: Double) {
        let gap = 3.0, show = min(n, 1 + Int((width - 140) / (21 + gap))), others = Double(show - 1)
        let wide = n == 1 ? width : max(140, (width - gap * others) / Double(show))
        return (show, gap, wide, others > 0 ? (width - wide - gap * others) / others : 0)
    }
    static func inset(_ glass: Bool) -> Double { glass ? 12 : 0 }
    // the first one you can see. only rolls when it has to, and keeps a neighbour in view
    static func roll(_ first: Int, open: Int, show: Int, of n: Int) -> Int {
        max(min(min(max(first, open + 2 - show), max(open - 1, 0)), n - show), 0)
    }
    // which one's under your finger
    static func tab(at x: Double, in r: ClosedRange<Double>, of n: Int, open: Int, first: Int) -> Int {
        let t = tabs(n, in: (r.upperBound - r.lowerBound) * size.width), step = t.rest + t.gap
        let p = (x - r.lowerBound) * size.width, start = Double(open - first) * step
        if p < start { return first + max(Int(p / step), 0) }
        return p < start + t.wide ? open : min(open + 1 + Int((p - start - t.wide) / step), first + t.show - 1)
    }

    // the little name over the key you're on, and where its middle goes. nil if the key's already a word, or shows its own title
    static func tip(_ i: Int, _ bar: AppBar, frames: [(x: Double, width: Double)?], _ readings: [String: Reading], first: Int, inset: Double) -> (name: String, x: Double, width: Double)? {
        guard bar.controls.indices.contains(i), let f = frames[i] else { return nil }
        let c = bar.controls[i]
        var name = c.name(readings[c.id]), mid = f.x + f.width / 2
        if c.kind == .song || c.label != nil && !c.careful || c.word(readings[c.id]) == name && Control.wide(name) - 12 <= f.width { return nil }
        if c.id == AppBar.lastApp, f.width > c.width + 1 { return nil }   // open, and then the one you're on says it
        if c.kind == .picker, c.id != AppBar.lastApp, let r = readings[c.id], r.items.indices.contains(r.index) {
            let t = tabs(r.items.count, in: f.width - inset), all = t.wide + Double(t.show - 1) * (t.rest + t.gap)
            if !r.items[r.index].isEmpty { name = r.items[r.index] }
            mid += Double(r.index - first) * (t.rest + t.gap) + (t.wide - all) / 2
        }
        let w = min((name as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 13, weight: .medium)]).width.rounded(.up) + 24, 360)
        return (name, min(max(mid, w / 2), size.width - w / 2), w)
    }
}
