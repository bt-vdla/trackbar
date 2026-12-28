// trackbar probe: raw touches, cursor hold and haptic ticks, before there's any UI
// run: ./tools/probe.sh   (it's a tiny .app so the Accessibility switch is only for this)
import AppKit
import os

setvbuf(stdout, nil, _IOLBF, 0)
let stripY: Float = 0.82   // top 18%. y goes 0 bottom -> 1 top
let notches: Float = 20

// --- the private multitouch framework, loaded by hand ---
let mt = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)

func sym<T>(_ name: String, _: T.Type) -> T? {
    guard let mt, let p = dlsym(mt, name) else { return nil }
    return unsafeBitCast(p, to: T.self)
}

struct MTPoint { var x: Float; var y: Float }
struct MTReadout { var pos: MTPoint; var vel: MTPoint }
struct Finger {   // same layout the framework hands us, 96 bytes
    var frame: Int32
    var timestamp: Double
    var identifier: Int32
    var state: Int32      // 3 hovering, 4 landing, 5 touching, 6 lifting
    var foo3: Int32
    var foo4: Int32
    var normalized: MTReadout
    var size: Float
    var pressure: Float
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var mm: MTReadout
    var zero2a: Int32
    var zero2b: Int32
    var density: Float
    var down: Bool { (3...5).contains(state) }
}

typealias Dev = UnsafeMutableRawPointer
typealias FrameCallback = @convention(c) (Dev?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32

// --- who owns the touch ---
// a finger belongs to the strip if it *landed* there. sliding up into it doesn't count
struct Strip {
    var owned: Set<Int32> = []
    var seen: Set<Int32> = []
    var others = 0
    var otherMovedAt = -1.0
    var lastOwnedAt = -1.0
    var lastFrameAt = -1.0

    mutating func frame(_ fingers: [Finger], at t: Double) {
        let down = fingers.filter(\.down)
        let ids = Set(down.map(\.identifier))
        for f in down where !seen.contains(f.identifier) && f.normalized.pos.y > stripY { owned.insert(f.identifier) }
        seen = ids
        owned.formIntersection(ids)
        let rest = down.filter { !owned.contains($0.identifier) }
        others = rest.count
        if rest.contains(where: { hypot($0.normalized.vel.x, $0.normalized.vel.y) > 0.03 }) { otherMovedAt = t }
        if !owned.isEmpty { lastOwnedAt = t }
        lastFrameAt = t
    }

    // if frames ever stop coming (sleep etc) let go, or the cursor would be stuck
    func active(_ t: Double) -> Bool {
        if !owned.isEmpty { return t - lastFrameAt < 0.25 }
        return others == 0 && t - lastOwnedAt < 0.08   // leftovers right after lifting
    }
    func holdMoves(_ t: Double) -> Bool { active(t) && t - otherMovedAt > 0.05 }
    func holdClicks(_ t: Double) -> Bool { active(t) && others == 0 }
}

if CommandLine.arguments.contains("--check") { selfCheck(); exit(0) }

func selfCheck() {
    func f(_ id: Int32, _ y: Float, vx: Float = 0, state: Int32 = 5) -> Finger {
        Finger(frame: 0, timestamp: 0, identifier: id, state: state, foo3: 0, foo4: 0,
               normalized: MTReadout(pos: MTPoint(x: 0.5, y: y), vel: MTPoint(x: vx, y: 0)), size: 1, pressure: 0, angle: 0,
               majorAxis: 0, minorAxis: 0, mm: MTReadout(pos: MTPoint(x: 0, y: 0), vel: MTPoint(x: 0, y: 0)),
               zero2a: 0, zero2b: 0, density: 0)
    }
    func expect(_ ok: Bool, _ what: String) { print(ok ? "ok  " : "FAIL", what); if !ok { exit(1) } }
    expect(MemoryLayout<Finger>.stride == 96, "finger is 96 bytes")
    var s = Strip()
    s.frame([f(1, 0.9)], at: 1)
    expect(s.holdMoves(1) && s.holdClicks(1), "landing in the strip holds moves + clicks")
    s.frame([f(1, 0.5, vx: 1)], at: 1.01)
    expect(s.holdMoves(1.01), "still held after sliding out of the strip")
    s.frame([f(1, 0.9), f(2, 0.4, vx: 1)], at: 1.02)
    expect(!s.holdMoves(1.02) && !s.holdClicks(1.02), "a second finger moving below works normally")
    s.frame([f(1, 0.9, vx: 1), f(2, 0.4)], at: 1.2)
    expect(s.holdMoves(1.2), "strip finger sliding while another rests stays held")
    expect(!s.holdMoves(2), "lets go if frames stop")
    s.frame([], at: 2.1)
    s.frame([f(3, 0.6, vx: 1)], at: 2.2); s.frame([f(3, 0.95, vx: 1)], at: 2.3)
    expect(!s.holdMoves(2.3) && !s.holdClicks(2.3), "sliding up from below never triggers")
}

let create = sym("MTDeviceCreateDefault", (@convention(c) () -> Dev?).self)
let register = sym("MTRegisterContactFrameCallback", (@convention(c) (Dev, FrameCallback) -> Void).self)
let start = sym("MTDeviceStart", (@convention(c) (Dev, Int32) -> Int32).self)
let getID = sym("MTDeviceGetDeviceID", (@convention(c) (Dev, UnsafeMutablePointer<UInt64>) -> Int32).self)
let builtIn = sym("MTDeviceIsBuiltIn", (@convention(c) (Dev) -> Bool).self)
let maybeDev = create?()
if maybeDev == nil || register == nil || start == nil || getID == nil { print("✗ can't read the trackpad"); exit(1) }
let dev = maybeDev!
var devID: UInt64 = 0
_ = getID!(dev, &devID)
print("trackpad: \(builtIn?(dev) == true ? "built-in" : "external")")

// --- haptics. the motor call blocks ~3.6 ms so it gets its own queue ---
final class Motor {
    typealias Play = @convention(c) (Dev, Dev, UInt32, Float, Float) -> Int32
    let q = DispatchQueue(label: "ticks", qos: .userInteractive)
    let ref: CFTypeRef
    let actuate: @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32
    let make: @convention(c) (CFDictionary, Int32) -> Dev?
    let play: Play

    init?() {
        guard let c = sym("MTActuatorCreateFromDeviceID", (@convention(c) (UInt64) -> Unmanaged<CFTypeRef>?).self),
              let o = sym("MTActuatorOpen", (@convention(c) (CFTypeRef) -> Int32).self),
              let a = sym("MTActuatorActuate", (@convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32).self),
              let m = sym("MTActuationCreateFromDictionary", (@convention(c) (CFDictionary, Int32) -> Dev?).self),
              let p = sym("MTActuationActuate", Play.self),
              let r = c(devID)?.takeRetainedValue(), o(r) == 0 else { return nil }
        ref = r; actuate = a; make = m; play = p
    }

    func preset(_ id: Int32) -> () -> Int32 { { self.actuate(self.ref, id, 0, 0, 0) } }

    // one short bump, no tone on top. that's what makes it a notch and not a buzz
    func bump(_ amp: Double, _ ms: Double) -> () -> Int32 {
        let d: [String: Any] = ["BaseWaveform": ["Type": "Gaussian", "Amplitude": amp, "DurationMS": ms], "Tones": [Any]()]
        guard let shape = make(d as CFDictionary, 0) else { return { -1 } }   // kept for the whole run
        let me = Unmanaged.passUnretained(ref).toOpaque()
        return { self.play(shape, me, 0, 1, 0) }
    }
}
let maybeMotor = Motor()
if maybeMotor == nil { print("✗ can't open the haptic motor"); exit(1) }
let motor = maybeMotor!
print("haptic motor: open")

let feels: [(String, () -> Int32)] = [
    ("A  apple's public api", {
        DispatchQueue.main.async { NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) }
        return 0
    }),
    ("B  built-in #3", motor.preset(3)),
    ("C  built-in #4", motor.preset(4)),
    ("D  built-in #6", motor.preset(6)),
    ("E  custom, light", motor.bump(0.3, 3)),
    ("F  custom, medium", motor.bump(0.6, 4)),
    ("G  custom, firm", motor.bump(1.0, 6)),
]

// --- shared between the touch thread, the event tap and the printer ---
struct Shared {
    var strip = Strip()
    var feel = 1
    var notch: Int?
    var lastX: Float = 0
    var line = ""
    var gaps: [Double] = []
    var lastFrame = 0.0
    var ticks = 0, tickFails = 0
    var sizeMin: Float = 99, sizeMax: Float = 0
    var pressMax: Float = 0
    var anchor: CGPoint?
    var drift = 0.0
    var heldMoves = 0, heldClicks = 0, heldScrolls = 0, passed = 0, reenabled = 0
    var subtypes: [Int64: Int] = [:]
}
let shared = OSAllocatedUnfairLock(uncheckedState: Shared())
func now() -> Double { Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9 }

let onFrame: FrameCallback = { _, data, n, _, _ in
    let t = now()
    let fingers = data.map { Array(UnsafeBufferPointer(start: $0.assumingMemoryBound(to: Finger.self), count: Int(n))) } ?? []
    let fire: Int? = shared.withLockUnchecked { s in
        // time it by when frames land here, the pad's own stamps run on a different clock
        if t - s.lastFrame < 0.05 { s.gaps.append(t - s.lastFrame) }
        s.lastFrame = t
        let wasOwned = !s.strip.owned.isEmpty
        s.strip.frame(fingers, at: t)
        if !wasOwned, !s.strip.owned.isEmpty { s.anchor = CGEvent(source: nil)?.location }
        s.line = fingers.filter(\.down).map { f in
            s.sizeMin = min(s.sizeMin, f.size); s.sizeMax = max(s.sizeMax, f.size)
            s.pressMax = max(s.pressMax, f.pressure)
            return String(format: "[#%d x %.3f y %.3f size %.2f press %.0f%@]", f.identifier, f.normalized.pos.x, f.normalized.pos.y,
                          f.size, f.pressure, s.strip.owned.contains(f.identifier) ? " STRIP" : "")
        }.joined(separator: " ")
        guard let f = fingers.first(where: { s.strip.owned.contains($0.identifier) }) else { s.notch = nil; return nil }
        // has to get a bit past the edge, so resting on one doesn't rattle
        let pos = f.normalized.pos.x * notches
        guard let old = s.notch else { s.notch = Int(pos); return nil }
        guard pos < Float(old) - 0.15 || pos > Float(old + 1) + 0.15 else { return nil }
        s.notch = Int(pos)
        s.ticks += 1
        return CommandLine.arguments.contains("--quick") ? nil : s.feel
    }
    if let fire {
        motor.q.async { if feels[fire].1() != 0 { shared.withLockUnchecked { $0.tickFails += 1 } } }
    }
    return 0
}
register!(dev, onFrame)
let started = start!(dev, 0)
if started != 0 { print("✗ trackpad wouldn't start (\(started))"); exit(1) }

// --- cursor hold: an event tap that eats trackpad events while the strip has a finger ---
var tap: CFMachPort?
var eatenButtons: Set<Int64> = []   // only touched on the tap thread

let onEvent: CGEventTapCallBack = { _, type, e, _ in
    let pass = Unmanaged.passUnretained(e)
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        shared.withLockUnchecked { $0.reenabled += 1 }
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        return pass
    }
    let t = now()
    let button = e.getIntegerValueField(.mouseEventButtonNumber)
    let eat: Bool = shared.withLockUnchecked { s in
        switch type {
        case .mouseMoved:
            s.subtypes[e.getIntegerValueField(.mouseEventSubtype), default: 0] += 1
            guard s.strip.holdMoves(t) else { s.anchor = s.strip.active(t) ? e.location : nil; s.passed += 1; return false }
            s.heldMoves += 1
            // did it really stay put?
            if let a = s.anchor, let p = CGEvent(source: nil)?.location { s.drift = max(s.drift, hypot(p.x - a.x, p.y - a.y)) }
            return true
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            guard s.strip.holdClicks(t) else { return false }
            eatenButtons.insert(button); s.heldClicks += 1
            return true
        // an up or drag goes wherever its down went, so nothing gets stuck pressed
        case .leftMouseUp, .rightMouseUp, .otherMouseUp: return eatenButtons.remove(button) != nil
        case .leftMouseDragged, .rightMouseDragged, .otherMouseDragged: return eatenButtons.contains(button)
        case .scrollWheel:
            guard s.strip.holdClicks(t) else { return false }
            s.heldScrolls += 1
            return true
        default: return false
        }
    }
    return eat ? nil : pass
}

func startTap() -> Bool {
    let types: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp,
                                .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged, .scrollWheel]
    let mask = types.reduce(CGEventMask(0)) { $0 | 1 << $1.rawValue }
    guard let p = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
                                    eventsOfInterest: mask, callback: onEvent, userInfo: nil) else { return false }
    tap = p
    Thread.detachNewThread {
        CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, p, 0), .commonModes)
        CGEvent.tapEnable(tap: p, enable: true)
        CFRunLoopRun()
    }
    return true
}

// --- the guided run ---
func show(_ title: String, _ secs: Double) {
    print("\n== \(title)  (\(Int(secs))s)")
    let end = now() + secs
    var last = ""
    while now() < end {
        Thread.sleep(forTimeInterval: 0.25)
        let l = shared.withLockUnchecked { $0.line }
        if l != last, !l.isEmpty { print("   " + l) }
        last = l
    }
}

func report() {
    let s = shared.withLockUnchecked { $0 }
    func mid(_ a: [Double]) -> Double { a.isEmpty ? 0 : a.sorted()[a.count / 2] }
    func p99(_ a: [Double]) -> Double { a.isEmpty ? 0 : a.sorted()[min(a.count - 1, a.count * 99 / 100)] }
    print("\n== results")
    if s.gaps.isEmpty { print("touches: none seen") } else {
        print(String(format: "touches: %d frames, %.0f a sec, gap %.1f ms typical, %.1f ms worst 1%%", s.gaps.count, Double(s.gaps.count) / s.gaps.reduce(0, +), mid(s.gaps) * 1000, p99(s.gaps) * 1000))
        print(String(format: "size %.2f to %.2f, pressure up to %.0f", s.sizeMin, s.sizeMax, s.pressMax))
    }
    print("ticks: \(s.ticks) sent, \(s.tickFails) failed")
    if tap == nil { print("cursor hold: NOT TESTED, no Accessibility") } else {
        print("cursor hold: ate \(s.heldMoves) moves, \(s.heldClicks) clicks, \(s.heldScrolls) scrolls. let \(s.passed) moves through")
        print(String(format: "cursor drift while held: %.1f px", s.drift))
        print("tap restarts: \(s.reenabled), move subtypes: \(s.subtypes)")
    }
    print("== done")
}

func run() {
    if CommandLine.arguments.contains("--quick") {   // no prompts, no ticks, just check everything opens
        print("accessibility: \(AXIsProcessTrusted() ? "on" : "off"), tap: \(startTap() ? "ok" : "refused")")
        show("quick look", 4)
        return report()
    }
    if !AXIsProcessTrusted() {
        print("\nturn on Trackbar Probe in System Settings > Privacy & Security > Accessibility. i'll wait 2 min")
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
        let end = now() + 120
        while !AXIsProcessTrusted(), now() < end { Thread.sleep(forTimeInterval: 0.5) }
    }
    print(startTap() ? "cursor hold: ready" : "cursor hold: off, no Accessibility")

    show("1/5 mouse around like normal, stay off the top", 8)
    show("2/5 slide along the very top edge. the cursor shouldn't move", 12)
    show("3/5 press down hard on the top edge a few times. nothing should click", 8)
    show("4/5 rest a finger on the top edge, mouse with another finger below", 10)
    print("\n== 5/5 keep sliding along the top edge and remember which letter feels best")
    for i in feels.indices {
        shared.withLockUnchecked { $0.feel = i }
        show(feels[i].0, 7)
    }
    report()
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
Thread.detachNewThread { run(); exit(0) }
app.run()
