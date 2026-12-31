import AppKit

// what each one says to your finger, so you don't have to look
enum Tick: CaseIterable {
    case seam, edge, lit, next     // sliding along: the same key's other half, a new key, one that's on, and the smart one
    case notch, deep, wall         // sliders: a step, the middle, and the end of the line
    case firm, off, on, no         // pressing: did it, something went quiet, something came back, are you sure?
    case half, ease                // like a camera: focused, and let go again
}

// the trackpad's haptic motor, driven directly so we pick the shape. apple's api only has three fixed taps
final class Motor {
    static let shared = Motor()
    var strength: Float = 0.7
    var onTick: ((Tick) -> Void)?   // film mode clicks along

    // one or more bumps. how hard, how long it takes, and how long after it starts the next one does. all ms
    typealias Bump = (amp: Double, ms: Double, gap: Double)
    static func bumps(_ t: Tick) -> [Bump] {
        switch t {
        case .seam: [(0.22, 3, 0)]
        case .edge: [(0.35, 3, 0)]
        case .lit: [(0.65, 5, 0)]
        case .next: [(0.35, 3, 38), (0.6, 4, 0)]
        case .notch: [(0.6, 4, 0)]
        case .deep: [(1, 9, 0)]
        case .wall: [(1, 6, 30), (0.7, 10, 0)]
        case .firm: [(1, 6, 0)]
        case .off: [(1, 14, 0)]
        case .on: [(0.4, 3, 55), (0.8, 4, 0)]
        case .no: [(0.8, 5, 48), (0.8, 5, 48), (0.8, 5, 0)]
        case .half: [(0.5, 3, 0)]
        case .ease: [(0.25, 3, 0)]
        }
    }
    // the little ones get skipped if you're going fast, or it turns into a buzz. these never do
    static func matters(_ t: Tick) -> Bool { ![.seam, .edge, .lit, .notch].contains(t) }

    private let q = DispatchQueue(label: "ticks", qos: .userInteractive)   // a tick blocks ~3.6 ms
    private var ref: CFTypeRef?
    private var shapes: [Tick: [(shape: MT.Ref, gap: Double)]] = [:]
    private var last = 0.0
    private let play = MT.sym("MTActuationActuate", (@convention(c) (MT.Ref, MT.Ref, UInt32, Float, Float) -> Int32).self)

    func open(_ id: UInt64) {
        guard let create = MT.sym("MTActuatorCreateFromDeviceID", (@convention(c) (UInt64) -> Unmanaged<CFTypeRef>?).self),
              let open = MT.sym("MTActuatorOpen", (@convention(c) (CFTypeRef) -> Int32).self),
              let make = MT.sym("MTActuationCreateFromDictionary", (@convention(c) (CFDictionary, Int32) -> MT.Ref?).self),
              let r = create(id)?.takeRetainedValue(), open(r) == 0 else { return }
        ref = r
        // short bumps with no tone on top. that's what makes it a notch and not a buzz
        for t in Tick.allCases {
            shapes[t] = Motor.bumps(t).compactMap { b in
                let shape: [String: Any] = ["BaseWaveform": ["Type": "Gaussian", "Amplitude": b.amp, "DurationMS": b.ms], "Tones": [Any]()]
                return make(shape as CFDictionary, 0).map { ($0, b.gap) }
            }
        }
    }

    // scale = softer, for the quiet end of a slider
    func tick(_ kind: Tick, _ scale: Double = 1) {
        let t = now()
        guard Motor.matters(kind) || t - last > 0.014 else { return }
        last = t
        onTick?(kind)
        guard strength > 0.01 else { return }
        guard let ref, let shape = shapes[kind], !shape.isEmpty, let play else {
            NSHapticFeedbackManager.defaultPerformer.perform(Motor.matters(kind) ? .levelChange : .alignment, performanceTime: .now)
            return
        }
        let level = strength * Float(min(max(scale, 0.3), 1)), to = Unmanaged.passUnretained(ref).toOpaque()
        q.async {
            for s in shape {
                _ = play(s.shape, to, 0, level, 0)
                if s.gap > 0 { Thread.sleep(forTimeInterval: s.gap / 1000) }
            }
        }
    }
}
