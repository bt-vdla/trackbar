import AppKit
import CoreAudio

// something's using your mic and your speakers at the same time? that's a call. macOS knows, and doesn't need to ask you first
// whatsapp and facetime get their own mute button pressed, so they know. for everybody else it's the mic itself, and that works even for the ones in your browser. only for Do.strip
enum Call {
    typealias App = (id: String, hears: Bool, talks: Bool)
    private static let system = AudioObjectID(kAudioObjectSystemObject)
    // the mics we muted, and how loud they were if that's how we did it. written down, so if we crash or your AirPods are back in their case, they still get it back
    private static var hushed = UserDefaults.standard.dictionary(forKey: "hushed") as? [String: Double] ?? [:] {
        didSet { if hushed != oldValue { UserDefaults.standard.set(hushed, forKey: "hushed") } }
    }
    private static var wanted = UserDefaults.standard.bool(forKey: "muted") {   // you said mute, and it's us keeping your mic off
        didSet { if wanted != oldValue { UserDefaults.standard.set(wanted, forKey: "muted") } }
    }
    private static var with: Set<String> = []            // who you're talking through
    private static var since: [String: Double] = [:]     // and who's only just started
    private static var held: [Mic] = []
    private static var known: Set<AudioObjectID> = []    // mics that tell us when they're on
    private static var ticks = 0, watching = false, busy = false
    private static var gone: Double?                     // when they let go of your mic

    // what the key and the menu bar show
    static var tell: (_ on: Bool, _ muted: Bool) -> Void = { _, _ in }
    private static var state = (on: false, muted: false) {
        didSet { let who = state.on ? with.first ?? since.keys.first : nil; seat.with { sitting = who }; if state != oldValue { let s = state; DispatchQueue.main.async { tell(s.on, s.muted) } } }
    }
    // between two rooms nobody's got your mic for a bit. you're still muted, so the key stays
    // but if one of them can't be muted there's no key, or it'd say you're muted when you're not. unless the app does it
    static func says(_ mics: [(can: Bool, quiet: Bool)], app: Bool? = nil, wanted: Bool) -> (on: Bool, muted: Bool) {
        if app == true { return (true, true) }
        if mics.isEmpty { return (wanted, wanted) }
        return app == nil && !mics.allSatisfy(\.can) ? (false, false) : (true, mics.allSatisfy { $0.can && $0.quiet })
    }
    // the app you're on a call in. the part that's got your mic is often a helper, so it's whoever's name it starts with. fine from anywhere
    private static let seat = Lock()
    private static var sitting: String?
    static var room: String? {
        guard let who = seat.with({ sitting })?.lowercased() else { return nil }
        if who.hasPrefix("com.apple.avconferenced") { return "com.apple.FaceTime" }
        return NSWorkspace.shared.runningApplications.first { a in a.activationPolicy == .regular && a.bundleIdentifier.map { who.hasPrefix($0.lowercased()) } == true }?.bundleIdentifier
    }
    // on a call in this one? muted, some of them let go of your mic. so then it's whether teams has a leave button up. only for Do.q
    static func here(_ id: String) -> Bool {
        if room == id { return true }
        guard id == "com.microsoft.teams2", sounds(id) else { return false }   // looking through its windows isn't free
        return Buttons.has(id, ["Leave", "Leave call", "Hang up"]) && Buttons.has(id, ["Mute mic", "Unmute mic", "Mute", "Unmute"])
    }
    private static func sounds(_ id: String) -> Bool {
        ids(system, kAudioHardwarePropertyProcessObjectList).contains {
            (ask($0, kAudioProcessPropertyIsRunningOutput, UInt32(0)) == 1 || ask($0, kAudioProcessPropertyIsRunningInput, UInt32(0)) == 1) && text($0, kAudioProcessPropertyBundleID)?.lowercased().hasPrefix(id.lowercased()) == true
        }
    }
    static var ours: Bool { wanted && gone == nil && state.muted }
    static var muted: Bool {
        get { state.muted }
        set {
            ticks = 0
            goal = (newValue, newValue ? 2 : 1, now() + 6)
            let m = inputs().filter(\.running)
            if newValue {
                wanted = true
                with.formUnion(since.keys)
                hush(m)   // right now. the app's next, and it might be slow
            } else {
                // something else muted it? then you want that one back. but if it was us, leave the ones you keep off alone
                if !m.contains(where: { hushed[$0.uid] != nil }) { m.filter(\.quiet).forEach { $0.speak(nil) } }
                free()
            }
            check()
        }
    }

    // --- the app's own mute ---
    // it's in their menu, and that works from anywhere. we go by the shortcut, so it doesn't matter what language you're in
    private static let apps = ["net.whatsapp.whatsapp": ("net.whatsapp.WhatsApp", 4), "com.apple.avconferenced": ("com.apple.FaceTime", 1)]   // ⌃⌘M, ⇧⌘M
    private static var app: (id: String, keys: Int)?
    // its tick runs about a second behind. so at first we don't know, and once we've pressed it it's whatever we made it
    private static var guess: (muted: Bool?, until: Double)?
    // what you asked for, till the app's done it. if you just clicked it in there we'd flip it back, so muting gets another go. unmuting doesn't, or it could put you on air
    private static var goal: (muted: Bool, tries: Int, until: Double)?
    private static var last: Bool?
    private static var stuck = false

    // nil = no call in there
    private static var item: AXUIElement? {
        stuck = false
        guard let app, let p = NSRunningApplication.runningApplications(withBundleIdentifier: app.id).first?.processIdentifier, let bar = get(AXUIElementCreateApplication(p), kAXMenuBarAttribute) else { return nil }
        for top in kids(bar as! AXUIElement).dropFirst() { for menu in kids(top) { for i in kids(menu) {
            if stuck { return nil }
            if get(i, kAXMenuItemCmdCharAttribute) as? String == "M", get(i, kAXMenuItemCmdModifiersAttribute) as? Int == app.keys { return get(i, kAXEnabledAttribute) as? Bool == true ? i : nil }
        } } }
        return nil
    }
    private static func press(_ on: Bool) -> Bool {
        guard let item else { return false }
        AXUIElementPerformAction(item, kAXPressAction as CFString)   // slow to answer doesn't mean it didn't hear us
        guess = (on, now() + 2)
        return true
    }
    private static func get(_ e: AXUIElement, _ a: String) -> CFTypeRef? {
        guard !stuck else { return nil }
        var v: CFTypeRef?
        let r = AXUIElementCopyAttributeValue(e, a as CFString, &v)
        if r == .cannotComplete { stuck = true }
        return r == .success ? v : nil
    }
    private static func kids(_ e: AXUIElement) -> [AXUIElement] { get(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] }

    // --- keeping an eye on it ---
    static func begin() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.25)   // that's for all of us. a stuck app shouldn't hold up your mic
        listen(system, kAudioHardwarePropertyDevices)
        wake()
    }
    private static func listen(_ o: AudioObjectID, _ s: AudioObjectPropertySelector) {
        var a = AudioObjectPropertyAddress(mSelector: s, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
        AudioObjectAddPropertyListenerBlock(o, &a, Do.strip) { _, _ in wake() }
    }
    // a mic went on or off, or there's your AirPods
    private static func wake() {
        if !wanted { giveBack() }
        for m in inputs() where known.insert(m.id).inserted { listen(m.id, kAudioDevicePropertyDeviceIsRunningSomewhere) }
        check()
    }
    static func check() {
        let (m, was, sure) = look()
        var app = was
        gone = m.isEmpty ? gone ?? now() : nil
        if wanted {
            switch next(m.map(\.quiet), gone: gone.map { now() - $0 } ?? 0) {
            case .wait: break
            case .free: free()
            case .hush: hush(m)
            }
            // it knows? then your mic can go back on, or you couldn't dictate while you're muted
            if app == true, sure { free() }
        }
        if app != nil, let g = goal {
            if now() > g.until || sure && app == g.muted { goal = nil }
            else if app != g.muted, g.tries > 0, press(g.muted) { goal!.tries -= 1; app = g.muted }
        }
        if app == true, let guess, now() < guess.until, !m.allSatisfy(\.can) { app = false }   // don't say it till we've seen it
        state = says(m.map { ($0.can, $0.quiet) }, app: app, wanted: wanted)
        watch()
    }
    static func free() {
        wanted = false; held = []; ticks = 0
        giveBack()
    }
    // only crossed off once it really worked
    private static func giveBack() {
        for m in inputs() { if let was = hushed[m.uid] { m.speak(was); if !m.quiet { hushed[m.uid] = nil } } }
    }

    // only while something's using your mic, or one's slow to come back
    private static func watch() {
        let quick = wanted || !hushed.isEmpty && ticks < 20   // it's not here? we'll hear about it when it is
        guard !watching, quick || busy else { return }
        watching = true
        Do.strip.asyncAfter(deadline: .now() + (quick ? 0.25 : state.on ? 1 : 3)) { watching = false; tick() }
    }
    private static func tick() {
        ticks += 1
        if !wanted { giveBack() }
        // some apps turn your mic up by themselves
        if wanted, ticks % 4 != 0 { hush(held); watch() } else { check() }
    }
    enum Next { case wait, free, hush }
    static func next(_ quiet: [Bool], gone: Double) -> Next {
        // call's over, so you get your mic back. but changing rooms takes a few seconds, and that shouldn't put you back on air
        if quiet.isEmpty { return gone > 10 ? .free : .wait }
        // or you put your AirPods in. you said muted, so those too
        return quiet.contains(false) ? .hush : .wait
    }
    private static func hush(_ mics: [Mic]) {
        held = mics
        for m in mics where m.can && !m.quiet { if let was = m.hush() { hushed[m.uid] = hushed[m.uid] ?? was } }
    }

    // the mics being used, if it's a call. and if the app's muted you, nil if it can't say
    private static func look() -> (mics: [Mic], app: Bool?, sure: Bool) {
        let ps: [App] = ids(system, kAudioHardwarePropertyProcessObjectList).compactMap {
            let i = ask($0, kAudioProcessPropertyIsRunningInput, UInt32(0)) == 1, o = ask($0, kAudioProcessPropertyIsRunningOutput, UInt32(0)) == 1
            return i || o ? (text($0, kAudioProcessPropertyBundleID) ?? "", i, o) : nil
        }
        let on = callers(ps, before: with), used = inputs().filter(\.running)
        since = on.reduce(into: [:]) { $0[$1] = since[$1] ?? now() }
        // dictation makes a little sound while it's listening, and that's not another call
        let real = on.filter { with.contains($0) || now() - since[$0]! > 5 }
        with = wanted ? with.union(real) : real
        let who = real.isEmpty ? on : real
        busy = !used.isEmpty
        app = who.count == 1 ? apps[who.first!] : nil   // on two calls? then it's the mic, that gets both
        let i = item, ticked = i.map { !(get($0, kAXMenuItemMarkCharAttribute) as? String ?? "").isEmpty }
        if stuck {   // so it's whatever it was. and if we just pressed it, that's still on its way
            if goal != nil { guess = (last, now() + 2) }
            return (used, last, false)
        }
        guard let ticked else { guess = nil; last = nil; return (who.isEmpty ? [] : used, nil, true) }
        let g = guess ?? (nil, now() + 2), sure = now() >= g.until
        guess = g
        last = sure ? ticked : g.muted
        return (used, last, sure)
    }
    // some apps listen in one process and talk in another. dictation and recorders only listen, so they don't count
    // before = it was a call a second ago and it's still got your mic, they've just gone quiet
    static func callers(_ ps: [App], before: Set<String> = []) -> Set<String> {
        func family(_ s: String) -> String { s.split(separator: ".").prefix(3).joined(separator: ".").lowercased() }
        return Set(ps.filter { p in p.hears && (p.talks || before.contains(family(p.id)) || !p.id.isEmpty && ps.contains { $0.talks && family($0.id) == family(p.id) }) }.map { family($0.id) })
    }

    private struct Mic {
        let id: AudioDeviceID, uid: String
        private static let mute = kAudioDevicePropertyMute, loud = kAudioDevicePropertyVolumeScalar
        var running: Bool { ask(id, kAudioDevicePropertyDeviceIsRunningSomewhere, UInt32(0)) == 1 }
        // all the way down isn't always silent. on a macbook's own mic it's only 12 dB quieter
        var can: Bool { can(Mic.mute) || can(Mic.loud) && (ask(id, kAudioDevicePropertyVolumeRangeDecibels, AudioValueRange(), kAudioObjectPropertyScopeInput)?.mMinimum ?? 0) <= -60 }
        var quiet: Bool { can(Mic.mute) ? ask(id, Mic.mute, UInt32(0), kAudioObjectPropertyScopeInput) == 1 : ask(id, Mic.loud, Float32(1), kAudioObjectPropertyScopeInput) == 0 }
        // -1 = it had a mute. if not, how loud it was. nil = didn't work
        func hush() -> Double? {
            if can(Mic.mute) { return put(Mic.mute, UInt32(1)) ? -1 : nil }
            let was = ask(id, Mic.loud, Float32(0), kAudioObjectPropertyScopeInput) ?? 0
            return was > 0 && put(Mic.loud, Float32(0)) ? Double(was) : nil
        }
        func speak(_ was: Double?) {
            if can(Mic.mute) { _ = put(Mic.mute, UInt32(0)) }
            else { _ = put(Mic.loud, Float32(was.map { $0 > 0 ? $0 : 0.5 } ?? 0.5)) }   // no idea how loud it was, somebody else turned it down
        }
        private func can(_ s: AudioObjectPropertySelector) -> Bool {
            var a = AudioObjectPropertyAddress(mSelector: s, mScope: kAudioObjectPropertyScopeInput, mElement: 0), yes = DarwinBoolean(false)
            return AudioObjectHasProperty(id, &a) && AudioObjectIsPropertySettable(id, &a, &yes) == noErr && yes.boolValue
        }
        private func put<T: BitwiseCopyable>(_ s: AudioObjectPropertySelector, _ v: T) -> Bool {
            var a = AudioObjectPropertyAddress(mSelector: s, mScope: kAudioObjectPropertyScopeInput, mElement: 0), v = v
            return AudioObjectSetPropertyData(id, &a, 0, nil, UInt32(MemoryLayout<T>.size), &v) == noErr
        }
    }
    // real ones. teams and krisp add pretend mics that say sure when you mute them and then don't, and the real one's running behind those anyway
    private static func inputs() -> [Mic] {
        let pretend = [kAudioDeviceTransportTypeVirtual, kAudioDeviceTransportTypeAggregate, kAudioDeviceTransportTypeAutoAggregate]
        return ids(system, kAudioHardwarePropertyDevices)
            .filter { !pretend.contains(ask($0, kAudioDevicePropertyTransportType, UInt32(0)) ?? 0) && !ids($0, kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput).isEmpty }
            .compactMap { d in text(d, kAudioDevicePropertyDeviceUID).map { Mic(id: d, uid: $0) } }
    }

    private static func ask<T: BitwiseCopyable>(_ o: AudioObjectID, _ s: AudioObjectPropertySelector, _ v: T, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> T? {
        var a = AudioObjectPropertyAddress(mSelector: s, mScope: scope, mElement: 0), v = v, n = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(o, &a, 0, nil, &n, &v) == noErr ? v : nil
    }
    private static func text(_ o: AudioObjectID, _ s: AudioObjectPropertySelector) -> String? {
        var a = AudioObjectPropertyAddress(mSelector: s, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0), v: Unmanaged<CFString>?, n = UInt32(MemoryLayout<CFString?>.size)
        return AudioObjectGetPropertyData(o, &a, 0, nil, &n, &v) == noErr ? v?.takeRetainedValue() as String? : nil
    }
    private static func ids(_ o: AudioObjectID, _ s: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [AudioObjectID] {
        var a = AudioObjectPropertyAddress(mSelector: s, mScope: scope, mElement: 0), n = UInt32(0)
        guard AudioObjectGetPropertyDataSize(o, &a, 0, nil, &n) == noErr, n > 0 else { return [] }
        var l = [AudioObjectID](repeating: 0, count: Int(n) / MemoryLayout<AudioObjectID>.size)
        return AudioObjectGetPropertyData(o, &a, 0, nil, &n, &l) == noErr ? Array(l.prefix(Int(n) / MemoryLayout<AudioObjectID>.size)) : []
    }
}
