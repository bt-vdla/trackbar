import AppKit
import Observation

// everything the bar draws. main thread only
@Observable final class Model {
    private(set) var bar: AppBar = .everywhere
    private(set) var zones = AppBar.everywhere.zones()
    private(set) var calling = false    // then your mic's on there too
    private(set) var opened: Int?       // the control strip key that's a slider right now
    var visible = false
    var x = 0.5
    var hover: Int?
    var touching = false                // finger's down. hover sticks around a bit longer so you can tap it
    var grabbed: Int?
    var readings: [String: Reading] = [:]
    var pulses: [String: Int] = [:]     // bumps when pressed, drives the bounce
    var wheel = 0.0                     // how far the jog wheel has spun, for drawing
    private(set) var firstTab = 0       // with a lot of tabs you only see some of them
    var front: NSRunningApplication?    // the app you're in. a few of them can share a bar
    @ObservationIgnored var posed = false   // --shot and --demo. draws, but never touches anything real

    @ObservationIgnored private var hand = Hand()
    @ObservationIgnored private var home = AppBar.everywhere   // what the control strip closes back to
    @ObservationIgnored private var shelf: [String: [String: Reading]] = [:]   // every other bar's readings, for when you're back
    @ObservationIgnored private var reading: String?           // the bar we're still waiting to hear about
    @ObservationIgnored private var asking = false             // same, for the strip
    @ObservationIgnored private var landed = false             // the bar was already up when you touched it, so you could see what you were aiming at
    @ObservationIgnored private var grabX = 0.0
    @ObservationIgnored private var slid = false               // really moved it, not just rested there
    @ObservationIgnored private var hiding: DispatchWorkItem?
    @ObservationIgnored private var settling: DispatchWorkItem?
    @ObservationIgnored private var polling: Timer?
    @ObservationIgnored private var linger = 1.0   // how long it stays once you let go
    @ObservationIgnored private var spun = 0.0
    @ObservationIgnored private var lastNotch = 0
    @ObservationIgnored private var atEnd = false
    @ObservationIgnored private var heard = 0.0   // last time the trackpad said anything
    @ObservationIgnored private var pending: [String: Double] = [:]   // newest slider value not sent yet
    @ObservationIgnored var onShow: (Bool) -> Void = { _ in }

    func use(_ b: AppBar) {
        guard b.id != home.id || b.edit != home.edit else { return }
        home = b
        put(b)
    }

    private func put(_ b: AppBar) {
        guard b.id != bar.id || b.edit != bar.edit else { return }
        if grabbed != nil { drop(cancel: true) }
        // two browsers both have Tabs. don't show one's in the other, or you'd pick the wrong one
        shelf[bar.id] = readings
        readings = (shelf[b.id] ?? [:]).merging(readings.filter { r in r.key == AppBar.mic.id || AppBar.strip.contains { $0.id == r.key } }) { $1 }
        bar = b.calling(calling)
        opened = nil
        landed = false
        zones = bar.zones()
        firstTab = 0
        for c in b.controls where c.kind == .picker { if let r = readings[c.id] { set(c, r) } }
        hover = hand.swap(zones)
        if visible { refresh() }
    }

    func handle(_ e: Strip.Event, _ t: Double, force: Double? = nil) {
        heard = now()
        switch e {
        case .down(let nx):
            x = nx
            linger = posed ? 1 : Settings.shared.stay
            touching = true
            hiding?.cancel(); settling?.cancel()
            if visible { wide(true) }
            landed = visible
            if !visible { put(home); open(nil); ring() }
            if visible, !posed { Cursor.hide(true) }
            run(hand.down(nx, t, shown: visible, zones))
        case .move(let nx):
            if nx != x { x = nx }
            let need = Settings.shared.push
            run(hand.move(nx, t, push: need > 0 ? force.map { $0 >= need } : nil, zones))
        case .up: run(hand.up(t, cancelled: false, zones))
        case .cancel:
            drop(cancel: true)
            run(hand.up(t, cancelled: true, zones))
            hover = nil
            if visible { refresh() }   // it might be showing a tab you never went to
        }
    }

    func press() { run(hand.press(zones)) }

    // sleep, lock, or anything else that means your finger's not really there anymore
    func letGo() {
        if touching { drop(cancel: true); run(hand.up(now(), cancelled: true, zones)) }
        if visible { hide(after: 0) } else { hiding?.cancel() }
    }

    private func run(_ outs: [Hand.Out]) {
        for o in outs {
            switch o {
            case .show: show()
            case .hover(let h):
                hover = h
                if opened != nil, h != nil, h != opened { open(nil) }
            case .tick: tick(.edge)
            case .press(let i, let tapped):
                let c = bar.controls[i]
                if c.id == AppBar.mic.id, !calling, !posed { continue }   // they hung up just before you pressed
                pulses[c.id, default: 0] += 1
                if tapped { tick(.firm) } else if !posed { Motor.shared.onTick?(.firm) }   // a real press already clicks by itself
                if c.flips { linger = max(linger, 3) }   // you haven't even seen those yet
                if c.flips { put(bar.id == AppBar.more.id ? home : .more); continue }
                let saw = readings[c.id]?.on ?? false
                // flip now, the refresh corrects it
                if c.oneOf != nil { for o in bar.controls where o.oneOf == c.oneOf { readings[o.id, default: Reading()].on = o.id == c.id } }
                else if c.read != nil, !c.mode, !c.level { readings[c.id, default: Reading()].on.toggle() }
                if c.id == "Mute" { readings["Volume", default: Reading()].hushed = !saw }   // it's got the same news
                // it said end show, but the show's already over? then don't start another one
                act(i) {
                    if c.id == AppBar.mic.id { Call.muted = !saw; return }   // what the key said, even if something's changed since
                    if c.mode, let r = c.read?(), r.on != saw { return }
                    c.run()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + (c.level ? 0.05 : 0.35)) { [weak self] in self?.refresh() }
            case .grab(let i): grab(i)
            case .drag(let i, let dx): drag(i, dx)
            case .drop: drop(cancel: false)
            case .lift:
                touching = false
                if calling { ring() }
                hide(after: linger)
                settle()
            }
        }
    }

    // if the app was stuck, or you've gone somewhere else since, do nothing. better than pressing its keys in the wrong app
    private func act(_ i: Int, _ what: @escaping () -> Void) {
        guard !posed else { return }
        let t = now(), apps = i < bar.mine ? bar.apps : [], strip = i >= bar.mine || bar.id == AppBar.more.id
        (apps.isEmpty ? Do.strip : Do.q).async {
            // volume and your mic do the same thing wherever you are, so late's fine
            guard strip || now() - t < 1 && (apps.isEmpty || apps.contains(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "")) else { return }
            what()
        }
    }

    private func tick(_ k: Tick) { if !posed { Motor.shared.tick(k) } }

    // --- show + hide ---
    private func show() {
        hiding?.cancel(); hiding = nil
        guard !visible else { return }
        onShow(true)
        visible = true
        if !posed { Cursor.hide(true) }
        up(true); wide(true)
        refresh()
        polling?.invalidate()
        polling = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.touching, !self.posed, now() - self.heard > 1 { self.letGo() } else { self.refresh() }
        }
    }

    private func hide(after s: Double) {
        hiding?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.hiding = nil
            self.polling?.invalidate()
            self.visible = false
            self.hover = nil
            if !self.posed { Cursor.hide(false) }
            self.up(false); self.wide(false)
            self.onShow(false)
        }
        if s == 0 { return w.perform() }   // right now, or it'd close whatever you open next
        hiding = w
        DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: w)
    }

    // while it's up you can land a bit low and it still counts. but if you've got it staying for ages, that's trackpad you want back
    private func wide(_ on: Bool) {
        if !posed { Trackpad.shared.lock.with { Trackpad.shared.strip.open = on } }
    }
    private func up(_ on: Bool) {
        if !posed { Trackpad.shared.lock.with { Trackpad.shared.strip.up = on } }
    }
    private func holding(_ on: Bool) {
        if !posed { Trackpad.shared.lock.with { Trackpad.shared.strip.grabbed = on } }
    }
    private func settle() {
        settling?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self, !self.touching else { return }
            self.wide(false)
            if !self.posed { Cursor.hide(false) }
        }
        settling = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: w)
    }

    // --- values ---
    // what we last heard from another bar, so the settings page has something real to draw
    func last(_ b: AppBar) -> [String: Reading] { (bar.id == b.id ? readings : shelf[b.id] ?? [:]) }

    private func set(_ c: Control, _ r: Reading) {
        if readings[c.id] != r { readings[c.id] = r }
        guard c.kind == .picker, let i = bar.controls.firstIndex(where: { $0.id == c.id }) else { return }
        let f = AppBar.roll(firstTab, open: r.index, show: AppBar.tabs(r.items.count, in: span(i).width * AppBar.size.width).show, of: r.items.count)
        if f != firstTab { firstTab = f }
    }
    // where the tabs really are. on glass they stop short of the round ends
    private func span(_ i: Int) -> Hand.Zone {
        let r = zones[i].range, e = AppBar.inset(Settings.shared.glass) / 2 / AppBar.size.width
        return Hand.Zone(range: r.lowerBound + e ... r.upperBound - e, drags: true)
    }
    func refresh() {
        guard !posed else { return }
        // a stuck app shouldn't collect a pile of these. or hold up your volume and your mic, those don't need it
        let id = bar.id, mine = id == AppBar.more.id ? 0 : bar.mine, app = reading != id, strip = !asking
        if app { reading = id }
        if strip {
            asking = true
            Do.strip.async { Call.check() }
        }
        for (i, c) in bar.controls.enumerated() {
            guard let read = c.read, i < mine ? app : strip else { continue }
            (i < mine ? Do.q : Do.strip).async { [weak self] in
                let r = read()
                DispatchQueue.main.async {
                    guard let self, self.bar.id == id else { return }
                    // don't yank a slider out from under your finger
                    if let g = self.grabbed, self.slid, self.bar.controls[g].id == c.id { return }
                    self.set(c, r)
                }
            }
        }
        if app { Do.q.async { [weak self] in DispatchQueue.main.async { if self?.reading == id { self?.reading = nil } } } }
        if strip { Do.strip.async { [weak self] in DispatchQueue.main.async { self?.asking = false } } }
    }

    func call(_ on: Bool, muted: Bool) {
        readings[AppBar.mic.id] = Reading(on: muted)
        guard on != calling else { return }
        calling = on
        // the keys next to it move over, so not under your finger. and it only goes once the bar's away, or you'd aim for it and hit the one that took its place
        if !touching, on || !visible { ring() }
    }
    private func ring() {
        let b = bar.calling(calling), was = hover.map { bar.controls[$0].id }
        guard b.controls.count != bar.controls.count else { return }
        bar = b
        zones = b.zones(open: opened)
        hover = b.controls.firstIndex { $0.id == was }
        hand.keep(hover)
    }

    // the strip's volume and brightness keys turn into sliders
    private func open(_ i: Int?) {
        guard i != opened else { return }
        opened = i
        zones = bar.zones(open: i)
    }

    private func grab(_ i: Int) {
        let c = bar.controls[i]
        grabbed = i; grabX = x
        if c.opens != nil { open(i) }
        holding(true)
        tick(.notch)
        // ask right now. what we heard last time might be old, and it'd jump to that
        if !posed, case .slider = c.kind, pending[c.id] == nil, let read = c.read { readings[c.id] = read() }
        var r = readings[c.id] ?? Reading()
        atEnd = false
        slid = c.kind != .song && c.kind != .picker
        switch c.kind {
        case .slider(let n): spun = r.value; lastNotch = Int((spun * Double(n)).rounded())
        case .song: break
        case .picker:
            // you could see the tabs, so it's the one you landed on. if not, you start from the one that's open
            guard landed, !r.items.isEmpty else { break }
            slid = true
            lastNotch = AppBar.tab(at: x, in: span(i).range, of: r.items.count, open: r.index, first: firstTab)
            spun = Double(lastNotch)
            r.index = lastNotch
            set(c, r)
        case .jog: spun = 0; lastNotch = 0
        case .button: break
        }
    }

    private func drag(_ i: Int, _ dx: Double) {
        guard grabbed == i else { return }
        let c = bar.controls[i]
        // how far your finger goes for all of it. same length as the line you're looking at
        let w = zones[i].range.upperBound - zones[i].range.lowerBound - (c.ends.left + c.ends.right) / AppBar.size.width
        var r = readings[c.id] ?? Reading()
        // resting on it to look shouldn't switch your tab or rewind your song
        if !slid {
            guard abs(x - grabX) > 0.012 else { return }
            slid = true
            spun = c.kind == .song ? r.value : Double(r.index)
            lastNotch = c.kind == .song ? Int((spun * 40).rounded()) : r.index
        }
        // relative, so grabbing it never makes the volume jump
        switch c.kind {
        case .slider(let n):
            slide(to: spun + dx / w, notches: n)
            r.value = spun
            if c.id == "Volume" { r.hushed = false; readings["Mute", default: Reading()].on = spun < 0.005 }   // sliding it unmutes you
            send(c, spun)
        case .song:
            guard r.seconds > 0 else { return }
            slide(to: spun + dx / w, notches: 40)
            r.value = spun
        case .picker:
            // your finger rolls a bit when you tap, and that's not a slide yet
            guard !r.items.isEmpty, abs(x - grabX) > 0.012 else { return }
            grabX = .infinity
            spun = min(max(spun + dx / zones[i].width * Double(r.items.count), 0), Double(r.items.count - 1))
            notch(Int(spun.rounded()), at: spun)
            r.index = lastNotch
        case .jog(let every):
            spun += dx / every
            wheel += dx
            let was = lastNotch
            notch(Int(spun.rounded()))
            let d = lastNotch - was
            if d != 0 { act(i) { for _ in 0..<abs(d) { c.step(d.signum()) } } }
        case .button: return
        }
        set(c, r)
    }

    private func slide(to v: Double, notches n: Int) {
        spun = min(max(v, 0), 1)
        // a proper thud when you hit the end, once
        let end = v <= 0 || v >= 1
        if end, !atEnd { tick(.firm); lastNotch = Int((spun * Double(n)).rounded()) }
        atEnd = end
        if !end { notch(Int((spun * Double(n)).rounded()), at: spun * Double(n)) }
    }

    private func notch(_ n: Int, at pos: Double? = nil) {
        guard n != lastNotch else { return }
        if let pos, abs(pos - Double(lastNotch)) < 0.6 { return }   // resting on an edge shouldn't rattle
        lastNotch = n
        tick(.notch)
    }

    private func drop(cancel: Bool) {
        guard let g = grabbed else { return }
        let c = bar.controls[g], r = readings[c.id] ?? Reading()
        grabbed = nil
        holding(false)
        guard !cancel, !posed else { return }
        if c.kind == .song, slid, r.seconds > 0 { let v = r.value; Do.q.async { c.write(v) } }
        if c.kind == .picker, slid, !r.items.isEmpty { tick(.firm); act(g) { c.pick(r) } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.refresh() }
    }

    // only ever send the newest value, so a fast slide doesn't queue up
    private func send(_ c: Control, _ v: Double) {
        guard !posed else { return }
        let busy = pending[c.id] != nil
        pending[c.id] = v
        guard !busy else { return }
        flush(c)
    }
    private func flush(_ c: Control) {
        guard let v = pending[c.id] else { return }
        Do.strip.async { [weak self] in
            c.write(v)
            DispatchQueue.main.async {
                guard let self else { return }
                if self.pending[c.id] == v { self.pending[c.id] = nil } else { self.flush(c) }
            }
        }
    }

    // for --shot
    func pose(_ b: AppBar, _ r: [String: Reading], x: Double, hover: Int?, grabbed: Int?) {
        posed = true
        bar = b; home = b; opened = grabbed.flatMap { b.controls[$0].opens == nil ? nil : $0 }; zones = b.zones(open: opened); readings = r; firstTab = 0
        for c in b.controls { if let r = r[c.id] { set(c, r) } }
        self.x = x; self.hover = hover; self.grabbed = grabbed
        touching = hover != nil
    }
}
