import AppKit
import Observation

// everything the bar draws. main thread only
@Observable final class Model {
    private(set) var bar: AppBar = .everywhere
    private(set) var zones = AppBar.everywhere.zones()
    private(set) var calling = false    // then your mic's on there too
    private(set) var peeking: Int?      // pressed lightly, so you're having a look
    private(set) var from: Double?      // where the key that's unfolded sits, so it grows out of there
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
    private(set) var firstApp = 0       // same for the apps. they can be open over your tabs, so they can't share
    var front: NSRunningApplication?    // the app you're in. a few of them can share a bar
    @ObservationIgnored var posed = false   // --shot and --demo. draws, but never touches anything real

    @ObservationIgnored private var hand = Hand()
    @ObservationIgnored private var home = AppBar.everywhere   // what the control strip closes back to
    @ObservationIgnored private var shelf: [String: [String: Reading]] = [:]   // every other bar's readings, for when you're back
    @ObservationIgnored private var reading: String?           // the bar we're still waiting to hear about
    @ObservationIgnored private var asking = false             // same, for the strip
    @ObservationIgnored private var tick0 = 0.0                // when you touched it
    @ObservationIgnored private var since = 0.0                // when these keys turned up
    @ObservationIgnored private var landed = false             // the bar was already up when you touched it, so you could see what you were aiming at
    @ObservationIgnored private var grabX = 0.0
    @ObservationIgnored private var soft = false               // you're part of the way to a click
    @ObservationIgnored private var start = Reading()          // the tab you were on when you grabbed them
    @ObservationIgnored private var wanted = 0                 // only the newest tab you're looking at matters
    @ObservationIgnored private var later: AppBar?             // looking at another app brings its bar. not till you're done, though
    @ObservationIgnored private var stop = 0                   // which way the wheel's run out
    @ObservationIgnored private var fresh = 0.0                // when the smart key last changed its mind
    @ObservationIgnored private var held = false               // pressing hard enough to keep hold of a slider
    @ObservationIgnored private var deciding: (i: Int, at: Double)?   // you've clicked one that unfolds. let go and it's just a click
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
        if peeking != nil { later = b; return }
        home = b
        put(b)
    }

    private func put(_ b: AppBar) {
        guard b.id != bar.id || b.edit != bar.edit else { return }
        deciding = nil
        if b.id != AppBar.folded, bar.id != AppBar.folded { from = nil }
        if grabbed != nil { drop(cancel: true) }
        // two browsers both have Tabs. don't show one's in the other, or you'd pick the wrong one
        shelf[bar.id] = readings
        readings = (shelf[b.id] ?? [:]).merging(readings.filter { r in r.key == AppBar.mic.id || AppBar.strip.contains { $0.id == r.key && !$0.onApp } }) { $1 }
        readings[AppBar.nextKey] = nil; readings[AppBar.rewind.id] = nil   // that was about the other app
        bar = b.calling(calling)
        opened = nil
        landed = false; since = now()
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
            touching = true; tick0 = now()
            hiding?.cancel(); settling?.cancel()
            if visible { wide(true) }
            landed = visible; soft = false; held = false
            if !visible { put(home); open(nil); ring() }
            if visible, !posed { Cursor.hide(true) }
            run(hand.down(nx, t, shown: visible, zones))
        case .move(let nx):
            if nx != x { x = nx }
            let need = Settings.shared.push
            // about halfway to a click. it lets go a bit lower than it starts, so it doesn't flutter
            let halfway = max(need, 75)
            soft = force.map { $0 >= (soft ? halfway - 20 : halfway) } ?? false
            // same again for keeping hold of a slider
            let hold = need > 0 ? need : 75
            let grip = force.map { $0 >= (held ? hold * 0.75 : hold) }
            held = grip ?? false
            decide(t, force)
            run(hand.move(nx, t, push: need > 0 ? force.map { $0 >= need } : nil, soft: soft, held: grip, zones))
        case .up: run(hand.up(t, cancelled: false, zones))
        case .cancel:
            deciding = nil
            drop(cancel: true)
            run(hand.up(t, cancelled: true, zones))
            hover = nil
            if visible { refresh() }   // it might be showing a tab you never went to
        }
    }

    func press() {
        run(hand.press(zones))
        if let g = grabbed, bar.controls[g].id == AppBar.lastApp { slid = true }   // you meant it, so letting go takes you there
    }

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
            case .tick: tick(feel(hover))
            case .press(let i, let tapped):
                // could be the start of a deeper one
                if !tapped, bar.controls[i].deep != nil { deciding = (i, now()); began = nil } else { pressed(i, tapped) }
            case .grab(let i): grab(i)
            case .drag(let i, let dx): drag(i, dx)
            case .drop: drop(cancel: false)
            case .free(let i):
                // out of the slider, and back on the bar
                drop(cancel: false)
                open(nil)
                landed = true
                hover = hand.land(zones)
                if bar.controls[i].peek == nil { tick(.ease) }
            case .half(let i): look(i)
            case .ease(let i): ease(i)
            case .full(let i): keep(i)
            case .lift:
                if let d = deciding { deciding = nil; pressed(d.i, false) }
                touching = false
                if calling { ring() }
                hide(after: linger)
                settle()
            }
        }
    }

    private func pressed(_ i: Int, _ tapped: Bool) {
        let c = bar.controls[i]
        if c.id == AppBar.mic.id, !calling, !posed { return }   // they hung up just before you pressed
        if c.careful, tapped { return tick(.no) }
        let looked = peeking == i
        peeking = nil
        if c.id == AppBar.nextKey { next(tapped: tapped, looked: looked); return }
        pulses[c.id, default: 0] += 1
        // the ones that turn something off, or on, say so. a real press already clicks by itself
        let k = said(c)
        if tapped { tick(k) } else if k != .firm { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.tick(k) } } else if !posed { Motor.shared.onTick?(.firm) }
        if looked {   // it's already done, so just leave it
            act(i, within: 5) { Peek.keep(c); Do.q.async { Habits.did(c) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.refresh() }
            return
        }
        if c.flips { linger = max(linger, 3) }   // you haven't even seen those yet
        if c.flips { put(bar.id == AppBar.more.id || bar.id == AppBar.folded && i == 0 ? home : .more); return }
        let saw = readings[c.id]?.on ?? false, mine = bar.mine, folded = bar.id == AppBar.folded
        // flip now, the refresh corrects it
        if c.oneOf != nil { for o in bar.controls where o.oneOf == c.oneOf { readings[o.id, default: Reading()].on = o.id == c.id } }
        else if c.read != nil, !c.mode, !c.level, c.kind == .button { readings[c.id, default: Reading()].on.toggle() }
        if c.id == "Mute" { readings["Volume", default: Reading()].hushed = !saw }   // it's got the same news
        // it said end show, but the show's already over? then don't start another one
        act(i) {
            if c.id == AppBar.mic.id { Call.muted = !saw; return }   // what the key said, even if something's changed since
            if c.mode, let r = c.read?(), r.on != saw { return }
            c.run()
            if i < mine, !folded { Do.q.async { Habits.did(c) } }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (c.level ? 0.05 : 0.35)) { [weak self] in self?.refresh() }
        if c.shuts { put(home) }
    }

    // --- pressing deeper ---
    static let deep = 250.0, hold = 0.4   // a click's about 150. or just keep it down
    @ObservationIgnored private var began: Double?
    private func decide(_ t: Double, _ force: Double?) {
        guard let d = deciding else { return }
        began = began ?? t
        if hover != d.i { deciding = nil; return }   // slid off it, so never mind
        if let force, force < 55 { deciding = nil; return pressed(d.i, false) }
        if force ?? 0 >= Model.deep || t - began! >= Model.hold { deciding = nil; unfold(d.i) }
    }
    private func unfold(_ i: Int) {
        guard let b = bar.unfolding(bar.controls[i]), let f = bar.frames()[i] else { return pressed(i, false) }
        from = (f.x + f.width / 2) / AppBar.size.width
        linger = max(linger, 6)   // you've got some reading to do
        tick(.deep)
        let ready = bar.controls[i].ready
        act(i) { ready() }
        put(b)
        landed = true
    }

    // if the app was stuck, or you've gone somewhere else since, do nothing. better than pressing its keys in the wrong app
    private func act(_ i: Int, within: Double = 1, _ what: @escaping () -> Void) {
        guard !posed else { return }
        let t = now(), app = bar.controls[i].onApp, apps = app ? [front?.bundleIdentifier ?? ""] : i < bar.mine ? bar.apps : [], strip = !app && (i >= bar.mine || bar.id == AppBar.more.id)
        (apps.isEmpty ? Do.strip : Do.q).async {
            // volume and your mic do the same thing wherever you are, so late's fine
            guard strip || now() - t < within && (apps.isEmpty || apps.contains(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "")) else { return }
            what()
        }
    }

    private func tick(_ k: Tick, _ scale: Double = 1) { if !posed { Motor.shared.tick(k, scale) } }

    // what sliding onto it feels like
    private func feel(_ i: Int?) -> Tick {
        guard let i, bar.controls.indices.contains(i) else { return .edge }
        let c = bar.controls[i]
        return Model.feel(c, readings[c.id])
    }
    static func feel(_ c: Control, _ r: Reading?) -> Tick {
        if c.id == AppBar.nextKey { return r?.title.isEmpty == false ? .next : .seam }
        if c.kind == .button, !c.level, !c.mode, r?.on == true || r?.lit == true { return .lit }
        return c.joined ? .seam : .edge
    }
    // and what pressing it does
    private func said(_ c: Control) -> Tick {
        let on = readings[c.id]?.on ?? false
        if c.id == "Mute" || c.id == AppBar.mic.id { return on ? .on : .off }
        if c.id == "Leave" { return on ? .off : .no }
        return .firm
    }

    // --- looking before you press ---
    private func look(_ i: Int) {
        let c = bar.controls[i]
        peeking = i
        tick(.half)
        switch c.peek {
        case .pick: guard slid else { peeking = nil; return }; show(c, i)
        case .own: if let id = readings[c.id]?.ids.first { act(i) { Next.peek(id) } }
        case nil: break
        default: act(i) { Peek.begin(c) }
        }
    }
    private func show(_ c: Control, _ i: Int) {
        guard let r = readings[c.id], !posed else { return }
        wanted += 1
        let n = wanted
        act(i) { [weak self] in
            guard let self, DispatchQueue.main.sync(execute: { self.wanted == n }) else { return }
            Peek.looking = true; c.pick(r); Peek.looking = false
        }
    }
    private func ease(_ i: Int) {
        guard peeking == i else { return }
        let c = bar.controls[i]
        peeking = nil
        tick(.ease)
        switch c.peek {
        case .pick:
            wanted += 1
            let was = start
            act(i, within: 5) { Peek.looking = true; c.pick(was); Peek.looking = false }
            settleOn(c, was)
        case .own: if let id = readings[c.id]?.ids.first { Do.q.async { Next.unpeek(id) } }   // you're somewhere else right now, that's the point
        case nil: break
        default: act(i, within: 5) { Peek.end(c) }
        }
        arrive()
    }
    // pressed all the way on a tab
    private func keep(_ i: Int) {
        let c = bar.controls[i]
        guard grabbed == i, c.kind == .picker, slid, let r = readings[c.id], !r.items.isEmpty else { peeking = nil; return }
        peeking = nil
        wanted += 1
        if !posed { Motor.shared.onTick?(.firm) }
        act(i, within: 5) { c.pick(r) }
        start = r
        settleOn(c, r)
        arrive()
    }
    // so lifting doesn't pick again, and sliding starts from here
    private func settleOn(_ c: Control, _ r: Reading) {
        slid = false; grabX = x; spun = Double(r.index); lastNotch = r.index
        set(c, r)
    }
    private func arrive() {
        guard let b = later else { return }
        later = nil
        // give it a moment to really be back
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.use(b) }
    }

    // --- the smart one ---
    private func next(tapped: Bool, looked: Bool) {
        guard let r = readings[AppBar.nextKey], let id = r.ids.first else { return tick(.seam) }
        // it changed right before you landed, so that's not the one you meant. or it can't be taken back, and that takes a real press
        guard tick0 - fresh > 0.35, !(tapped && r.careful) else { return tick(.no) }
        pulses[AppBar.nextKey, default: 0] += 1
        if tapped { tick(.firm) } else if !posed { Motor.shared.onTick?(.firm) }
        guard !posed, let i = bar.controls.firstIndex(where: { $0.id == AppBar.nextKey }) else { return }
        if looked { NSWorkspaceFront.id.map(Recent.moved); Do.q.async { Next.keep(id) } } else { act(i) { Next.go(id) } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.refresh() }
        arrive()
    }

    // --- show + hide ---
    private func show() {
        hiding?.cancel(); hiding = nil
        guard !visible else { return }
        onShow(true)
        visible = true; since = now()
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
        let apps = on && grabbed.map { bar.controls[$0].id == AppBar.lastApp } ?? false
        if !posed { Trackpad.shared.lock.with { Trackpad.shared.strip.grabbed = on; Trackpad.shared.strip.choosing = apps } }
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

    func first(_ c: Control) -> Int { c.id == AppBar.lastApp ? firstApp : firstTab }
    func set(_ c: Control, _ r: Reading) {
        if readings[c.id] != r { readings[c.id] = r }
        guard c.kind == .picker, let i = bar.controls.firstIndex(where: { $0.id == c.id }), c.opens == nil || opened == i, zones[i].range != AppBar.gone.range else { return }
        let f = AppBar.roll(first(c), open: r.index, show: AppBar.tabs(r.items.count, in: span(i).width * AppBar.size.width).show, of: r.items.count)
        guard f != first(c) else { return }
        if c.id == AppBar.lastApp { firstApp = f } else { firstTab = f }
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
            guard let read = c.read, i < mine || c.onApp ? app : strip else { continue }
            (i < mine || c.onApp ? Do.q : Do.strip).async { [weak self] in
                let r = read()
                DispatchQueue.main.async {
                    guard let self, self.bar.id == id else { return }
                    // don't yank a slider out from under your finger
                    if let g = self.grabbed, self.slid, self.bar.controls[g].id == c.id { return }
                    if let p = self.peeking, self.bar.controls[p].id == c.id { return }
                    if c.id == AppBar.nextKey {
                        // never changes under your finger
                        if self.touching, self.readings[c.id]?.ids.isEmpty == false { return }
                        if self.readings[c.id]?.ids != r.ids { self.fresh = now() }
                    }
                    self.set(c, r)
                }
            }
        }
        if app { Do.q.async { [weak self] in DispatchQueue.main.async { if self?.reading == id { self?.reading = nil } } } }
        if strip { Do.strip.async { [weak self] in DispatchQueue.main.async { self?.asking = false } } }
    }

    // works out what's next as soon as you get to an app, so it's there when you reach for it. never the reason macOS asks you something
    func prime() {
        guard !posed, !visible, bar.controls.contains(where: { $0.id == AppBar.nextKey }), let app = front?.bundleIdentifier else { return }
        Do.q.async { [weak self] in
            // most apps never get asked anything, so there's nothing to check
            guard !Permissions.bars.contains(where: { $0.apps.contains(app) }) || Permissions.look(app) != .ask else { return }
            let r = Next.read()
            DispatchQueue.main.async {
                guard let self, !self.visible, self.front?.bundleIdentifier == app else { return }
                self.readings[AppBar.nextKey] = r
            }
        }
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
        let apps = i.flatMap { bar.controls[$0].id == AppBar.lastApp ? readings[AppBar.lastApp] ?? Reading() : nil }
        if let i, let apps { bar.controls[i].opens = AppBar.reach(apps.items.count) }
        zones = bar.zones(open: i)
        if let i, let apps { firstApp = 0; set(bar.controls[i], apps) }
    }

    private func grab(_ i: Int) {
        let c = bar.controls[i]
        grabbed = i; grabX = x; stop = 0
        // you might've just switched, and it's as wide as what's in it
        if !posed, c.id == AppBar.lastApp, let read = c.read { readings[c.id] = read() }
        if c.opens != nil { open(i) }
        holding(true)
        tick(.notch)
        // ask right now. what we heard last time might be old, and it'd jump to that
        if !posed, case .slider = c.kind, pending[c.id] == nil, let read = c.read { readings[c.id] = read() }
        var r = readings[c.id] ?? Reading()
        atEnd = false
        start = r
        slid = c.kind != .song && c.kind != .picker || c.id == AppBar.lastApp && held
        switch c.kind {
        case .slider(let n): spun = r.value; lastNotch = Int((spun * Double(n)).rounded())
        case .song: break
        case .picker where c.id == AppBar.lastApp: spun = Double(r.index); lastNotch = r.index   // the newest's under your finger, wherever you landed
        case .picker:
            // you could see the tabs, so it's the one you landed on. if not, you start from the one that's open
            guard landed || c.firm && now() - since > 0.4, !r.items.isEmpty else { break }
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
            // still pressing? then you see every one you pass
            if peeking == i, r.index != readings[c.id]?.index { set(c, r); show(c, i) }
        case .jog(let every):
            // it's run out that way
            if stop != 0, dx * Double(stop) > 0 { return }
            stop = 0
            spun += dx / every
            wheel += dx
            let was = lastNotch
            notch(Int(spun.rounded()))
            let d = lastNotch - was
            if d != 0, let tries = c.tries {
                act(i) { [weak self] in
                    let ok = (0..<abs(d)).allSatisfy { _ in tries(d.signum()) }, r = c.read?()
                    DispatchQueue.main.async {
                        guard let self else { return }
                        if let r { self.set(c, r) }
                        if !ok, self.grabbed == i, self.stop == 0 { self.stop = d.signum(); self.spun = Double(self.lastNotch); self.tick(.wall) }
                    }
                }
                return
            }
            if d != 0 { act(i) { for _ in 0..<abs(d) { c.step(d.signum()) } } }
        case .button: return
        }
        set(c, r)
    }

    private func slide(to v: Double, notches n: Int) {
        spun = min(max(v, 0), 1)
        // a proper thud when you hit the end, once
        let end = v <= 0 || v >= 1
        if end, !atEnd { tick(.wall); lastNotch = Int((spun * Double(n)).rounded()) }
        atEnd = end
        if !end { notch(Int((spun * Double(n)).rounded()), at: spun * Double(n), of: n) }
    }

    private func notch(_ n: Int, at pos: Double? = nil, of: Int = 0) {
        guard n != lastNotch else { return }
        if let pos, abs(pos - Double(lastNotch)) < 0.6 { return }   // resting on an edge shouldn't rattle
        // the middle's deeper, and it gets stronger the further up you go
        if of > 1, (lastNotch * 2 < of) != (n * 2 < of) { tick(.deep) } else { tick(.notch, of > 1 ? 0.5 + 0.5 * Double(n) / Double(of) : 1) }
        lastNotch = n
    }

    private func drop(cancel: Bool) {
        guard let g = grabbed else { return }
        let c = bar.controls[g], r = readings[c.id] ?? Reading()
        grabbed = nil
        holding(false)
        if c.id == AppBar.lastApp { open(nil) }   // you're gone, so it's done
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
        bar = b; home = b; opened = nil; readings = r; zones = b.zones(); firstTab = 0
        if let g = grabbed, b.controls[g].opens != nil { open(g) }
        for c in b.controls { if let r = r[c.id] { set(c, r) } }
        self.x = x; self.hover = hover; self.grabbed = grabbed
        touching = hover != nil
    }
}
