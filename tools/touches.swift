// trackbar probe: prints raw trackpad touches and fires a haptic tick
// every time a finger in the top strip crosses a notch
// run: swift tools/touches.swift
import Foundation
import AppKit

// --- the private multitouch framework, loaded by hand ---
let mt = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
guard mt != nil else { print("can't load MultitouchSupport"); exit(1) }

struct MTPoint { var x: Float; var y: Float }
struct MTReadout { var pos: MTPoint; var vel: MTPoint }
struct Finger {   // same layout the framework hands us
    var frame: Int32
    var timestamp: Double
    var identifier: Int32
    var state: Int32
    var foo3: Int32
    var foo4: Int32
    var normalized: MTReadout
    var size: Float
    var zero1: Int32
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var mm: MTReadout
    var zero2a: Int32
    var zero2b: Int32
    var unk2: Float
}

typealias Callback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
typealias CreateDefault = @convention(c) () -> UnsafeMutableRawPointer?
typealias Register = @convention(c) (UnsafeMutableRawPointer?, Callback) -> Void
typealias Start = @convention(c) (UnsafeMutableRawPointer?, Int32) -> Void
typealias GetID = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<UInt64>) -> Int32
typealias ActCreate = @convention(c) (UInt64) -> Unmanaged<AnyObject>?
typealias ActOpen = @convention(c) (AnyObject) -> Int32
typealias Actuate = @convention(c) (AnyObject, Int32, UInt32, Float, Float) -> Int32

func sym<T>(_ name: String, _: T.Type) -> T? {
    guard let p = dlsym(mt, name) else { return nil }
    return unsafeBitCast(p, to: T.self)
}

guard let create = sym("MTDeviceCreateDefault", CreateDefault.self),
      let register = sym("MTRegisterContactFrameCallback", Register.self),
      let start = sym("MTDeviceStart", Start.self),
      let dev = create() else { print("no trackpad found"); exit(1) }

print("finger layout size:", MemoryLayout<Finger>.stride, "(should be 96)")

// --- haptics: try the actuator directly, fall back to the public api ---
var actuator: AnyObject?
var actuate: Actuate?
if let getID = sym("MTDeviceGetDeviceID", GetID.self),
   let aCreate = sym("MTActuatorCreateFromDeviceID", ActCreate.self),
   let aOpen = sym("MTActuatorOpen", ActOpen.self),
   let act = sym("MTActuatorActuate", Actuate.self) {
    var id: UInt64 = 0
    _ = getID(dev, &id)
    if let a = aCreate(id)?.takeRetainedValue() {
        let r = aOpen(a)
        print("actuator open:", r == 0 ? "ok" : "failed (\(r))")
        if r == 0 { actuator = a; actuate = act }
    }
}
if actuator == nil { print("no direct actuator, using NSHapticFeedbackManager") }

var hapticID: Int32 = 6   // 1..6 are different strengths, try them with keys below
func tick() {
    if let a = actuator, let act = actuate {
        _ = act(a, hapticID, 0, 0, 0)
    } else {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
}

// --- touches ---
let strip: Float = 0.82          // y above this = top strip (y goes 0 bottom -> 1 top)
var lastNotch: [Int32: Int] = [:]
var lastPrint = 0.0
var frames = 0
var firstStamp = 0.0

let cb: Callback = { _, data, n, stamp, _ in
    frames += 1
    if firstStamp == 0 { firstStamp = stamp }
    guard let data = data, n > 0 else { lastNotch.removeAll(); return 0 }
    let fingers = data.bindMemory(to: Finger.self, capacity: Int(n))
    var line = ""
    for i in 0..<Int(n) {
        let f = fingers[i]
        let x = f.normalized.pos.x, y = f.normalized.pos.y
        let inStrip = y > strip
        // a notch every 10% across the strip
        if inStrip {
            let notch = Int(x * 10)
            if let last = lastNotch[f.identifier], last != notch { tick() }
            lastNotch[f.identifier] = notch
        } else {
            lastNotch[f.identifier] = nil
        }
        line += String(format: " [id %d x %.2f y %.2f size %.2f%@]", f.identifier, x, y, f.size, inStrip ? " STRIP" : "")
    }
    if stamp - lastPrint > 0.1 {   // don't flood the terminal
        let rate = Double(frames) / max(stamp - firstStamp, 0.001)
        print(String(format: "%3.0f fps%@", rate, line))
        lastPrint = stamp
    }
    return 0
}

register(dev, cb)
start(dev, 0)

print("""

touch the trackpad. slide a finger along the very top edge to feel ticks.
type 1-6 then return to try a different haptic strength (now \(hapticID)). ctrl+c to quit.

""")
DispatchQueue.global().async {
    while let s = readLine() {
        if let v = Int32(s.trimmingCharacters(in: .whitespaces)), (1...16).contains(v) {
            hapticID = v; print("haptic id ->", v); tick()
        }
    }
}
RunLoop.main.run()
